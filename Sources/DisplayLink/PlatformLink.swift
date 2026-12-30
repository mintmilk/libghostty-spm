import AppKit

typealias PlatformView = NSView

struct Display: Hashable {
    let id: CGDirectDisplayID
}

@MainActor
extension Display {
    private struct CachedScreen {
        weak var screen: NSScreen?
        let display: Display
    }

    private static var cachedPrimary: Display?
    private static var cachedConnected: Set<Display>?
    private static var cachedScreens: [CachedScreen] = []

    init(_ screen: NSScreen) {
        let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        id = number?.uint32Value ?? CGMainDisplayID()
    }

    static var primary: Display {
        if let cachedPrimary {
            return cachedPrimary
        }
        let primary = Display(id: CGMainDisplayID())
        cachedPrimary = primary
        return primary
    }

    var isConnected: Bool {
        let connected = Self.cachedConnected ?? {
            let screens = Set(NSScreen.screens.map(Display.init))
            Self.cachedConnected = screens
            return screens
        }()
        return connected.contains(self)
    }

    static func invalidateCache() {
        cachedPrimary = nil
        cachedConnected = nil
        cachedScreens = []
    }

    static func showing(_ view: NSView) -> Display? {
        guard let screen = view.window?.screen else { return nil }
        if let entry = cachedScreens.first(where: { $0.screen === screen }) {
            return entry.display
        }
        let display = Display(screen)
        cachedScreens.removeAll { $0.screen == nil }
        cachedScreens.append(CachedScreen(screen: screen, display: display))
        return display
    }
}

@MainActor
final class PlatformLink {
    private nonisolated(unsafe) let link: CVDisplayLink

    init?(display: Display, frameRateRange: DisplayLinkFrameRateRange, onFrame: @escaping @MainActor (DisplayLinkFrame) -> Void) {
        var created: CVDisplayLink?

        let hostClockFrequency = CVGetHostClockFrequency()
        guard hostClockFrequency > 0,
              CVDisplayLinkCreateWithCGDisplay(display.id, &created) == kCVReturnSuccess,
              let link = created
        else { return nil }
        self.link = link

        let delivery = FrameDelivery(frameRateRange: frameRateRange, onFrame: onFrame)
        let status = CVDisplayLinkSetOutputHandler(link) { callbackLink, now, output, _, _ in
            let timestamp = TimeInterval(now.pointee.hostTime) / hostClockFrequency
            let outputTimestamp = TimeInterval(output.pointee.hostTime) / hostClockFrequency
            let actual = CVDisplayLinkGetActualOutputVideoRefreshPeriod(callbackLink)
            let nominal = output.pointee.videoTimeScale > 0
                ? TimeInterval(output.pointee.videoRefreshPeriod) / TimeInterval(output.pointee.videoTimeScale)
                : 0
            delivery.enqueue(
                timestamp: timestamp,
                outputTimestamp: outputTimestamp,
                refreshPeriod: actual > 0 ? actual : nominal,
            )
            return kCVReturnSuccess
        }
        guard status == kCVReturnSuccess, CVDisplayLinkStart(link) == kCVReturnSuccess else { return nil }
    }

    deinit {
        _ = CVDisplayLinkStop(link)
    }
}

final class FrameDelivery: @unchecked Sendable {
    private let onFrame: @MainActor (DisplayLinkFrame) -> Void
    private let schedule: @Sendable (@escaping @Sendable () -> Void) -> Void
    private let targetInterval: TimeInterval?
    private let lock = NSLock()
    private var isFrameQueued = false
    private var lastDelivered: TimeInterval = -.infinity

    init(
        frameRateRange: DisplayLinkFrameRateRange,
        onFrame: @escaping @MainActor (DisplayLinkFrame) -> Void,
        schedule: @escaping @Sendable (@escaping @Sendable () -> Void) -> Void = { DispatchQueue.main.async(execute: $0) },
    ) {
        let rate = frameRateRange.preferred > 0 ? frameRateRange.preferred : frameRateRange.maximum
        targetInterval = rate > 0 ? 1 / TimeInterval(rate) : nil
        self.onFrame = onFrame
        self.schedule = schedule
    }

    func enqueue(timestamp: TimeInterval, outputTimestamp: TimeInterval, refreshPeriod: TimeInterval) {
        let rawSpan = outputTimestamp - timestamp
        let period: TimeInterval = if refreshPeriod.isFinite && refreshPeriod > 0 {
            refreshPeriod
        } else if rawSpan.isFinite && rawSpan > 0 {
            rawSpan
        } else {
            targetInterval ?? (1.0 / 60.0)
        }
        let steps = targetInterval.map { max(1, ($0 / period).rounded()) } ?? 1
        let clock = (outputTimestamp.isFinite && outputTimestamp > 0) ? outputTimestamp : timestamp

        let shouldDeliver = lock.withLock {
            guard !isFrameQueued else { return false }
            if steps > 1, clock - lastDelivered < (steps - 0.5) * period {
                return false
            }
            lastDelivered = clock
            isFrameQueued = true
            return true
        }
        guard shouldDeliver else { return }

        let frame = DisplayLinkFrame(timestamp: timestamp, targetTimestamp: timestamp + steps * period)
        schedule { [self] in
            lock.withLock { isFrameQueued = false }
            MainActor.assumeIsolated { onFrame(frame) }
        }
    }
}

extension SharedDisplayLink {
    private static func observe(
        _ names: [Notification.Name],
        on center: NotificationCenter = .default,
        perform action: @escaping @MainActor () -> Void,
    ) {
        for name in names {
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated(action)
            }
        }
    }

    static func observeSystemEvents() {
        observe([NSWindow.didChangeScreenNotification, NSApplication.didChangeScreenParametersNotification]) {
            Display.invalidateCache()
            displaysDidChange()
        }
        observe([NSWorkspace.screensDidWakeNotification], on: NSWorkspace.shared.notificationCenter) {
            Display.invalidateCache()
            displaysDidChange()
        }
    }
}
