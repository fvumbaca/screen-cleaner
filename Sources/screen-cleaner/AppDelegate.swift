import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let timeout: TimeInterval
    private var sessionController: SessionController?

    init(timeout: TimeInterval) {
        self.timeout = timeout
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = SessionController(timeout: timeout)
        sessionController = controller
        controller.start()
    }
}
