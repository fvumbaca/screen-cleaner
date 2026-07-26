import AppKit
import Foundation

private let defaultTimeout: TimeInterval = 300

private func parseTimeout(from arguments: [String]) -> TimeInterval? {
    guard let flagIndex = arguments.firstIndex(of: "--timeout") else {
        return defaultTimeout
    }
    let valueIndex = flagIndex + 1
    guard valueIndex < arguments.count, let seconds = Double(arguments[valueIndex]), seconds > 0 else {
        return nil
    }
    return seconds
}

guard let timeout = parseTimeout(from: CommandLine.arguments) else {
    FileHandle.standardError.write(Data("Usage: screen-cleaner [--timeout <seconds>]\n".utf8))
    exit(64)
}

// Check permission before touching NSApplication/CGEventTap at all, so a
// denied grant never partially locks input without the ability to unlock it.
guard PermissionCheck.isTrusted() else {
    PermissionCheck.printInstructions()
    exit(1)
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)

let delegate = AppDelegate(timeout: timeout)
app.delegate = delegate
app.activate(ignoringOtherApps: true)
app.run()
