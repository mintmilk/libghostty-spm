//
//  TerminalColorScheme.swift
//  libghostty-spm
//

import GhosttyKit

public enum TerminalColorScheme: Sendable {
    case light
    case dark

    var ghosttyValue: ghostty_color_scheme_e {
        self == .light ? GHOSTTY_COLOR_SCHEME_LIGHT : GHOSTTY_COLOR_SCHEME_DARK
    }
}
