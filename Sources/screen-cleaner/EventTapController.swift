import CoreGraphics
import ScreenCleanerCore

final class EventTapController {
    // Media keys (volume/brightness/play) arrive as NX_SYSDEFINED events, a raw
    // CGEventType value not exposed as a named case in the public API.
    private static let systemDefinedEventType: UInt32 = 14

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    var onKeyDown: ((KeyEvent) -> Void)?

    private static let watchedEventTypes: [UInt32] = [
        CGEventType.keyDown.rawValue,
        CGEventType.keyUp.rawValue,
        CGEventType.flagsChanged.rawValue,
        CGEventType.leftMouseDown.rawValue,
        CGEventType.leftMouseUp.rawValue,
        CGEventType.rightMouseDown.rawValue,
        CGEventType.rightMouseUp.rawValue,
        CGEventType.otherMouseDown.rawValue,
        CGEventType.otherMouseUp.rawValue,
        CGEventType.mouseMoved.rawValue,
        CGEventType.leftMouseDragged.rawValue,
        CGEventType.rightMouseDragged.rawValue,
        CGEventType.otherMouseDragged.rawValue,
        CGEventType.scrollWheel.rawValue,
        systemDefinedEventType,
        CGEventType.tapDisabledByTimeout.rawValue,
    ]

    func start() -> Bool {
        var eventMask: CGEventMask = 0
        for eventType in Self.watchedEventTypes {
            eventMask |= (CGEventMask(1) << eventType)
        }

        // passUnretained, not passRetained: eventTap below holds a strong CFMachPort
        // reference on self, so a retained refcon would form self -> tap -> self and
        // leak permanently. This relies on the caller invoking stop() before self
        // deallocates, which SessionController's teardown guarantees.
        let refcon = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: { _, type, event, refcon in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let controller = Unmanaged<EventTapController>.fromOpaque(refcon).takeUnretainedValue()
                return controller.handle(type: type, event: event)
            },
            userInfo: refcon
        ) else {
            return false
        }

        eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // A tap that stays disabled after a timeout would silently stop blocking input.
        if type == .tapDisabledByTimeout {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return nil
        }

        if type == .keyDown {
            let keyCode = UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))
            var modifiers: ModifierFlags = []
            let flags = event.flags
            if flags.contains(.maskControl) { modifiers.insert(.control) }
            if flags.contains(.maskCommand) { modifiers.insert(.command) }
            if flags.contains(.maskShift) { modifiers.insert(.shift) }
            if flags.contains(.maskAlternate) { modifiers.insert(.option) }
            onKeyDown?(KeyEvent(keyCode: keyCode, modifiers: modifiers))
        }

        // Every event is swallowed, including ones macOS would otherwise reserve
        // (Cmd+Tab, Spotlight, Mission Control, media keys).
        return nil
    }
}
