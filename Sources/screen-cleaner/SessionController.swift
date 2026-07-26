import AppKit
import Dispatch
import ScreenCleanerCore

final class SessionController {
    private let stateMachine: SessionStateMachine
    private let overlay = OverlayWindowController()
    private let eventTap = EventTapController()
    private let sleepAssertion = SleepAssertionController()

    private var tickTimer: Timer?
    private var sigintSource: DispatchSourceSignal?
    private var sigtermSource: DispatchSourceSignal?
    private var cursorHidden = false
    private var hasTornDown = false

    init(timeout: TimeInterval) {
        stateMachine = SessionStateMachine(duration: timeout)
    }

    func start() {
        installSignalHandlers()

        // Input blocking must be confirmed active before any window goes up or the
        // cursor is hidden, so a failure here never leaves the screen half-locked.
        eventTap.onKeyDown = { [weak self] keyEvent in
            self?.handle(keyEvent)
        }
        guard eventTap.start() else {
            FileHandle.standardError.write(Data("screen-cleaner: failed to start the input event tap.\n".utf8))
            teardown(shouldTerminate: false)
            exit(1)
        }

        overlay.showWindows()
        render(stateMachine.state)
        NSCursor.hide()
        cursorHidden = true
        sleepAssertion.acquire()

        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private func tick() {
        stateMachine.advance(by: 1.0)
        applyStateChange()
    }

    private func handle(_ keyEvent: KeyEvent) {
        stateMachine.handle(keyEvent)
        applyStateChange()
    }

    private func applyStateChange() {
        render(stateMachine.state)
        if case .exited = stateMachine.state {
            teardown(shouldTerminate: true)
        }
    }

    private func render(_ state: SessionState) {
        switch state {
        case .active:
            overlay.setMessage("Screen cleaning mode on. Ctrl+q to quit.")
        case .warning(let remaining):
            let seconds = Int(remaining.rounded(.up))
            overlay.setMessage("Exiting in \(seconds)s — press spacebar to continue cleaning")
        case .exited:
            break
        }
    }

    private func installSignalHandlers() {
        signal(SIGINT, SIG_IGN)
        signal(SIGTERM, SIG_IGN)
        sigintSource = makeSignalSource(SIGINT)
        sigtermSource = makeSignalSource(SIGTERM)
    }

    private func makeSignalSource(_ signalNumber: Int32) -> DispatchSourceSignal {
        let source = DispatchSource.makeSignalSource(signal: signalNumber, queue: .main)
        source.setEventHandler { [weak self] in self?.teardown(shouldTerminate: true) }
        source.resume()
        return source
    }

    private func teardown(shouldTerminate: Bool) {
        guard !hasTornDown else { return }
        hasTornDown = true

        tickTimer?.invalidate()
        tickTimer = nil
        eventTap.stop()
        if cursorHidden {
            NSCursor.unhide()
            cursorHidden = false
        }
        overlay.closeWindows()
        sleepAssertion.release()
        sigintSource?.cancel()
        sigtermSource?.cancel()

        if shouldTerminate {
            NSApp.terminate(nil)
        }
    }
}
