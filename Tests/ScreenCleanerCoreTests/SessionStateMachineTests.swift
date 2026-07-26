import XCTest
@testable import ScreenCleanerCore

final class SessionStateMachineTests: XCTestCase {
    private func ctrlQ() -> KeyEvent {
        KeyEvent(keyCode: KeyCode.q, modifiers: .control)
    }

    private func space() -> KeyEvent {
        KeyEvent(keyCode: KeyCode.space, modifiers: [])
    }

    private func ordinaryKey() -> KeyEvent {
        KeyEvent(keyCode: 0, modifiers: [])
    }

    func test_startsActiveWithConfiguredDuration() {
        let machine = SessionStateMachine(duration: 300)
        XCTAssertEqual(machine.state, .active(remaining: 300))
    }

    func test_transitionsToWarningExactlyAt30SecondsRemaining() {
        let machine = SessionStateMachine(duration: 300)
        machine.advance(by: 269)
        XCTAssertEqual(machine.state, .active(remaining: 31))

        machine.advance(by: 1)
        XCTAssertEqual(machine.state, .warning(remaining: 30))
    }

    func test_ordinaryKeyEventsDuringActiveDoNotAlterState() {
        let machine = SessionStateMachine(duration: 300)
        machine.handle(ordinaryKey())
        XCTAssertEqual(machine.state, .active(remaining: 300))
    }

    func test_ordinaryKeyEventsDuringWarningDoNotAlterState() {
        let machine = SessionStateMachine(duration: 300)
        machine.advance(by: 280)
        XCTAssertEqual(machine.state, .warning(remaining: 20))

        machine.handle(ordinaryKey())
        XCTAssertEqual(machine.state, .warning(remaining: 20))
    }

    func test_spacebarDuringWarningResetsToActiveWithFullDuration() {
        let machine = SessionStateMachine(duration: 300)
        machine.advance(by: 290)
        XCTAssertEqual(machine.state, .warning(remaining: 10))

        machine.handle(space())
        XCTAssertEqual(machine.state, .active(remaining: 300))
    }

    func test_spacebarDuringActiveHasNoEffect() {
        let machine = SessionStateMachine(duration: 300)
        machine.advance(by: 10)
        XCTAssertEqual(machine.state, .active(remaining: 290))

        machine.handle(space())
        XCTAssertEqual(machine.state, .active(remaining: 290))
    }

    func test_reachingZeroWhileInWarningProducesTimeoutExit() {
        let machine = SessionStateMachine(duration: 300)
        machine.advance(by: 290)
        XCTAssertEqual(machine.state, .warning(remaining: 10))

        machine.advance(by: 10)
        XCTAssertEqual(machine.state, .exited(reason: .timeout))
    }

    func test_ctrlQDuringActiveProducesUserQuitExitImmediately() {
        let machine = SessionStateMachine(duration: 300)
        machine.handle(ctrlQ())
        XCTAssertEqual(machine.state, .exited(reason: .userQuit))
    }

    func test_ctrlQDuringWarningProducesUserQuitExitImmediately() {
        let machine = SessionStateMachine(duration: 300)
        machine.advance(by: 290)
        XCTAssertEqual(machine.state, .warning(remaining: 10))

        machine.handle(ctrlQ())
        XCTAssertEqual(machine.state, .exited(reason: .userQuit))
    }

    func test_eventsAfterExitedAreIgnored() {
        let machine = SessionStateMachine(duration: 300)
        machine.handle(ctrlQ())
        XCTAssertEqual(machine.state, .exited(reason: .userQuit))

        machine.handle(space())
        machine.advance(by: 1)
        XCTAssertEqual(machine.state, .exited(reason: .userQuit))
    }

    func test_customTimeoutHonoredAsStartingDurationWithFixedWarningThreshold() {
        let machine = SessionStateMachine(duration: 60)
        machine.advance(by: 29)
        XCTAssertEqual(machine.state, .active(remaining: 31))

        machine.advance(by: 1)
        XCTAssertEqual(machine.state, .warning(remaining: 30))

        machine.advance(by: 30)
        XCTAssertEqual(machine.state, .exited(reason: .timeout))
    }

    func test_spacebarResetsToOriginalCustomDurationNotDefault() {
        let machine = SessionStateMachine(duration: 60)
        machine.advance(by: 50)
        XCTAssertEqual(machine.state, .warning(remaining: 10))

        machine.handle(space())
        XCTAssertEqual(machine.state, .active(remaining: 60))
    }
}
