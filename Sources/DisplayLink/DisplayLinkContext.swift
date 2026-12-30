import AppKit

@MainActor
public struct DisplayLinkContext {
    private enum Mode {
        case main
        case screen(Display)
        case view
    }

    private let mode: Mode
    private(set) weak var view: PlatformView?

    public static var main: DisplayLinkContext {
        .init(mode: .main)
    }


    public static func view(_ view: NSView) -> DisplayLinkContext {
        .init(mode: .view, view: view)
    }

    public static func screen(_ screen: NSScreen) -> DisplayLinkContext {
        .init(mode: .screen(Display(screen)))
    }

    var display: Display? {
        switch mode {
        case .main: Display.primary
        case let .screen(display): display.isConnected ? display : nil
        case .view: view.flatMap(Display.showing)
        }
    }
}

@MainActor
final class WindowAnchor: PlatformView {
    private let onWindowChange: @MainActor () -> Void

    init(attachingTo host: PlatformView, onWindowChange: @escaping @MainActor () -> Void) {
        self.onWindowChange = onWindowChange
        super.init(frame: host.bounds)
        isHidden = true
        autoresizingMask = [.width, .height]
        setAccessibilityElement(false)
        host.addSubview(self)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        onWindowChange()
    }
}
