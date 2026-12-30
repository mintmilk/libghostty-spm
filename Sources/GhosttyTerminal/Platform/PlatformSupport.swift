#if !os(macOS) || !arch(arm64) || targetEnvironment(macCatalyst)
#error("GhosttyTerminal requires Apple Silicon and macOS 14 or later.")
#endif
