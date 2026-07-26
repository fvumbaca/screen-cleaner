import ApplicationServices
import Foundation
import IOKit.hid

enum PermissionCheck {
    static func isTrusted() -> Bool {
        // A session-level CGEventTap that blocks/modifies events needs Accessibility
        // trust; listening to system-wide input events also needs Input Monitoring.
        AXIsProcessTrusted() && IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
    }

    static func printInstructions() {
        // Unsigned/ad-hoc binaries have the Accessibility grant recorded against
        // whatever process launched them (usually the terminal app), not this binary.
        let responsibleProcess = ProcessInfo.processInfo.environment["TERM_PROGRAM"] ?? "your terminal application"

        print("""
        screen-cleaner needs Accessibility permission to lock keyboard and mouse input.

        Because screen-cleaner runs from the terminal, macOS grants this permission to \
        \(responsibleProcess) rather than to screen-cleaner itself.

        To enable it:
          1. Open System Settings > Privacy & Security > Accessibility.
          2. Turn on the entry for \(responsibleProcess) (use "+" to add it if missing).
          3. Also enable it under System Settings > Privacy & Security > Input Monitoring.
          4. Run screen-cleaner again.
        """)
    }
}
