import IOKit.pwr_mgt

final class SleepAssertionController {
    private var assertionID: IOPMAssertionID = 0
    private var isAsserted = false

    func acquire() {
        guard !isAsserted else { return }
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypeNoDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "screen-cleaner cleaning session active" as CFString,
            &assertionID
        )
        isAsserted = (result == kIOReturnSuccess)
    }

    func release() {
        guard isAsserted else { return }
        IOPMAssertionRelease(assertionID)
        isAsserted = false
    }
}
