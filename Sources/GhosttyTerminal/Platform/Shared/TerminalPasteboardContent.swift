import Foundation
import UniformTypeIdentifiers

import AppKit

/// Reads pasteboard payloads for the terminal: file URLs as shell-escaped paths,
/// other URLs and strings verbatim, and (on UIKit) raw image/document data staged via
/// ``TerminalFileStaging``.
public enum TerminalPasteboardContent {
    /// Matches Ghostty's `getOpinionatedStringContents`: URLs first (file URLs shell-escaped),
    /// then the string, dropping iOS 17+ synthetic `public.url` coercions of scheme-like text
    /// such as `Worker: 04`.
    static func text(string: String?, urls: [URL]) -> String? {
        let urls = urls.filter { url in
            url.isFileURL || string.map { !isReading(of: $0, url) } ?? true
        }
        if !urls.isEmpty {
            return urls
                .map { $0.isFileURL ? TerminalShellEscape.escape($0.path) : $0.absoluteString }
                .joined(separator: " ")
        }
        guard let string, !string.isEmpty else { return nil }
        return string
    }

    private static func isReading(of string: String, _ url: URL) -> Bool {
        let urlText = (url.absoluteString.removingPercentEncoding ?? url.absoluteString)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let rawText = (string.removingPercentEncoding ?? string)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return urlText == rawText
    }

    static func text(from pasteboard: NSPasteboard = .general) -> String? {
        text(
            string: pasteboard.string(forType: .string),
            urls: (pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL]) ?? [],
        )
    }

    static func hasText(in pasteboard: NSPasteboard = .general) -> Bool {
        pasteboard.availableType(from: [.string]) != nil
            || pasteboard.canReadObject(forClasses: [NSURL.self])
    }
}

enum TerminalShellEscape {
    /// Matches Ghostty's `Shell.escape`. Works on scalars (not graphemes) because a combining
    /// mark after a space folds into one `Character`, yet the shell still splits on the space.
    private static let escapedCharacters: Set<Unicode.Scalar> = [
        "\\", " ", "(", ")", "[", "]", "{", "}", "<", ">", "\"", "'", "`",
        "!", "#", "$", "&", ";", "|", "*", "?", "\t",
    ]

    static func escape(_ string: String) -> String {
        var result = String.UnicodeScalarView()
        for scalar in string.unicodeScalars {
            if escapedCharacters.contains(scalar) {
                result.append("\\")
            }
            result.append(scalar)
        }
        return String(result)
    }
}
