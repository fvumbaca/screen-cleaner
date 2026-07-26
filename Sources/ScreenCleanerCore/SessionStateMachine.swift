import Foundation

public struct ModifierFlags: OptionSet, Sendable {
    public let rawValue: UInt

    public init(rawValue: UInt) {
        self.rawValue = rawValue
    }

    public static let control = ModifierFlags(rawValue: 1 << 0)
    public static let command = ModifierFlags(rawValue: 1 << 1)
    public static let shift = ModifierFlags(rawValue: 1 << 2)
    public static let option = ModifierFlags(rawValue: 1 << 3)
}

public enum KeyCode {
    public static let q: UInt16 = 12
    public static let space: UInt16 = 49
}

public struct KeyEvent: Sendable {
    public let keyCode: UInt16
    public let modifiers: ModifierFlags

    public init(keyCode: UInt16, modifiers: ModifierFlags) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }
}

public enum ExitReason: Sendable, Equatable {
    case userQuit
    case timeout
}

public enum SessionState: Sendable, Equatable {
    case active(remaining: TimeInterval)
    case warning(remaining: TimeInterval)
    case exited(reason: ExitReason)
}

/// Pure, OS-independent session lifecycle. Takes only abstracted inputs (time
/// deltas and simplified key-event descriptors) so it can run without a
/// display, event tap, or real input hardware.
public final class SessionStateMachine {
    public private(set) var state: SessionState

    private let duration: TimeInterval
    private let warningThreshold: TimeInterval

    public init(duration: TimeInterval = 300, warningThreshold: TimeInterval = 30) {
        self.duration = duration
        self.warningThreshold = warningThreshold
        self.state = .active(remaining: duration)
    }

    public func advance(by delta: TimeInterval) {
        let remaining: TimeInterval
        switch state {
        case .active(let r):
            remaining = r
        case .warning(let r):
            remaining = r
        case .exited:
            return
        }

        let newRemaining = remaining - delta
        if newRemaining <= 0 {
            state = .exited(reason: .timeout)
        } else if newRemaining <= warningThreshold {
            state = .warning(remaining: newRemaining)
        } else {
            state = .active(remaining: newRemaining)
        }
    }

    public func handle(_ event: KeyEvent) {
        if case .exited = state {
            return
        }

        if event.modifiers.contains(.control) && event.keyCode == KeyCode.q {
            state = .exited(reason: .userQuit)
            return
        }

        if event.keyCode == KeyCode.space, case .warning = state {
            state = .active(remaining: duration)
        }
    }
}
