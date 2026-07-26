# Screen Cleaner — Spec

## Problem Statement

Cleaning a MacBook's screen and keyboard is awkward while the machine is on: stray taps and trackpad contact while wiping can trigger app switches, keystrokes, accidental clicks, or system shortcuts (Spotlight, Mission Control, media keys). Turning the machine off avoids this but is slower and loses session state. There's no lightweight way to put the machine into a "safe to physically wipe down" mode that blocks all input while still leaving something visible on screen confirming the machine is locked down and how to get out of it.

## Solution

A macOS command-line utility, `screen-cleaner`, that when run immediately blacks out every connected display with a centered message ("Screen cleaning mode on. Ctrl+q to quit.") and blocks all keyboard and mouse/trackpad input at the OS level — including reserved system shortcuts like Cmd+Tab, Spotlight, Mission Control, and media keys. The only way out is pressing Ctrl+Q, or a 5-minute safety timeout that auto-exits if nothing happens (with a 30-second on-screen warning that can be reset by pressing spacebar). The display is kept from sleeping/dimming for the duration so the black screen and message stay visibly in control throughout.

## User Stories

1. As a laptop owner, I want to run a single command that immediately locks my keyboard and trackpad, so that I can wipe them down without triggering app switches, keystrokes, or clicks.
2. As a laptop owner, I want the screen to go fully black with a clear message when cleaning mode is on, so that I have visual confirmation the machine is locked and know how to exit.
3. As a laptop owner, I want reserved system shortcuts (Cmd+Tab, Spotlight, Mission Control, media keys) blocked too, not just regular app input, so that an accidental keypress during cleaning can't switch apps, open Spotlight, or change volume/brightness.
4. As a laptop owner with an external monitor connected, I want every connected display to go black, so that I can safely clean any screen without it showing stray content or accepting input.
5. As a laptop owner, I want mouse/trackpad clicks, movement, and scrolling blocked and the cursor hidden, so that wiping the trackpad doesn't trigger clicks, hot corners, or gestures, and no cursor is left visible on the black screen.
6. As a laptop owner, I want to exit cleaning mode instantly with Ctrl+Q, so that I can quickly resume work once I'm done cleaning.
7. As a laptop owner, I want cleaning mode to automatically exit after 5 minutes of the session running, so that the machine can never be stuck permanently locked if something goes wrong with the exit combo or the input-blocking mechanism.
8. As a laptop owner who needs more time, I want a 30-second on-screen warning before the timeout fires, so that I'm not surprised by an unexpected exit mid-clean.
9. As a laptop owner who needs more time, I want to press spacebar during that warning to reset the timer back to a fresh 5 minutes, so that I can extend a thorough cleaning session without restarting the tool.
10. As a laptop owner, I want the display to stay awake and undimmed for the duration of cleaning mode, so that macOS's own display-sleep settings don't interrupt the black screen before my session's own timer does.
11. As a first-time user, I want to be told clearly if the tool lacks the OS permission it needs (Accessibility/Input Monitoring), so that I know exactly what to do in System Settings before the tool will run, and so it never partially locks input without the ability to unlock it.
12. As a laptop owner, I want the tool to run as a normal terminal command (`screen-cleaner`) available from any directory, so that I don't need to remember a project path or build step to use it.
13. As a power user, I want to optionally override the session length via a `--timeout` flag, so that I can tune the safety window without editing source code.
14. As a laptop owner, I want to see a Dock icon while cleaning mode is active, so that I have an additional visual/system-level confirmation the tool is running.

## Implementation Decisions

- **Language/runtime:** Native Swift, built as an executable with Swift Package Manager (`Package.swift`). Installed via `swift build -c release` and copying/symlinking the resulting binary into `/usr/local/bin`, so it runs as the `screen-cleaner` command.
- **Process model:** A single AppKit-based process (`NSApplication`) run from the CLI entry point. Activation policy is `.regular` while active, so a Dock icon appears during the session.
- **Startup sequence:** On launch, immediately (no countdown/delay) check Accessibility/Input Monitoring permission status.
  - If not granted: print instructions to enable it under System Settings → Privacy & Security, then exit without creating any window or event tap.
  - If granted: proceed straight to creating the black windows and starting the session.
- **Display coverage:** Enumerate all `NSScreen`s and create one borderless, black, topmost window per screen so every connected display goes black simultaneously.
- **Input blocking:** A single `CGEventTap` (session-level, e.g. `.cgSessionEventTap`) intercepts and swallows keyboard and mouse/trackpad events (key down/up, mouse down/up/moved/dragged, scroll wheel) system-wide — including events macOS would otherwise reserve for itself (Cmd+Tab, Spotlight, Mission Control, media keys). The cursor is hidden (`NSCursor.hide()`) for the duration.
- **Exit combo:** The event tap callback checks each key-down event for Ctrl+Q (Control modifier + Q keycode). On match, it triggers immediate app teardown (release event tap, show cursor, close windows, release display-sleep assertion, terminate) — single press, no hold-to-confirm.
- **Session state machine (the core seam, see Testing Decisions):** A pure, OS-independent module owns session lifecycle:
  - States: `active(remaining: TimeInterval)`, `warning(remaining: TimeInterval)`, `exited(reason: .userQuit | .timeout)`.
  - Starts in `active` with a fixed duration (default 5 minutes / 300s, overridable via `--timeout <seconds>`).
  - Transitions to `warning` when 30 seconds remain, independent of any input activity — ordinary keyboard/mouse events captured by the tap do NOT reset or extend the timer.
  - While in `warning`, a spacebar key-down event resets the state back to `active` with the full original duration restored.
  - If the timer reaches zero while in `warning` (no spacebar seen), transitions to `exited(.timeout)`.
  - A Ctrl+Q key-down event at any state transitions directly to `exited(.userQuit)`.
  - This module takes abstracted inputs only (a time tick / elapsed delta, and simplified key-event descriptors — keycode + modifier flags) and has no dependency on `CGEventTap`, `NSWindow`, or `NSScreen`, so it can run entirely in-process without a display or real input hardware.
- **UI rendering:** The window content driven by the state machine's current state:
  - `active`: centered white text "Screen cleaning mode on. Ctrl+q to quit." on a black background.
  - `warning`: centered white text is replaced with a countdown message (e.g. "Exiting in Ns — press spacebar to continue cleaning"), updating each second.
  - On `exited`: teardown as described above; process exits.
- **Sleep prevention:** On session start, assert a display-sleep-prevention (`IOPMAssertionCreateWithName` with `kIOPMAssertionTypeNoDisplaySleep`, i.e. the same mechanism `caffeinate` uses) and release it on any exit path (`.userQuit`, `.timeout`, or abnormal termination via signal handler).
- **Signal handling:** Standard `SIGINT`/`SIGTERM` handlers perform the same teardown (release event tap, assertion, cursor, windows) so the process can still be cleanly stopped externally (e.g. via Activity Monitor or a remote session) if needed.
- **CLI surface:** `screen-cleaner` with no arguments runs with all defaults. `screen-cleaner --timeout <seconds>` overrides the default 300-second session length. No other flags in scope.

## Testing Decisions

- Good tests here exercise the session state machine purely through its public inputs (time ticks, key-event descriptors) and assert on its output state (`active`/`warning`/`exited` and remaining time) — never reaching into private timer fields or mocking `CGEventTap`/`NSWindow` internals.
- **In scope for testing:** the session state machine module only —
  - Starts in `active` with the configured duration.
  - Transitions to `warning` exactly when 30 seconds remain.
  - Ordinary (non-spacebar, non-Ctrl+Q) key/mouse events during `active` or `warning` do not alter remaining time or state.
  - A spacebar event during `warning` resets to `active` with the full duration restored; a spacebar event during `active` has no effect.
  - Reaching zero remaining time while in `warning` produces `exited(.timeout)`.
  - A Ctrl+Q event during `active` or `warning` produces `exited(.userQuit)` immediately, regardless of remaining time.
  - A custom `--timeout` value is honored as the starting duration and the fixed 30-second warning threshold still applies relative to it.
  - Time is injected (e.g. via an explicit `advance(by:)` call or injected clock) rather than relying on real `Date()`/sleeps, so tests run deterministically and instantly.
- **Out of scope for testing:** `CGEventTap` creation/callback wiring, `NSWindow`/`NSScreen` window creation and multi-display fan-out, the Accessibility permission check itself, the `IOPMAssertion` sleep-prevention calls, and Dock activation-policy behavior — these are thin, unmockable OS adapters and are validated by manual/exploratory testing on real hardware instead.
- No existing test prior art in this repo (new project); use standard `XCTest` (or `swift-testing`, whichever the project's Swift toolchain default favors) for the state machine's unit tests, consistent with standard Swift Package Manager test target conventions.

## Out of Scope

- Menu-bar resident mode, hotkey-triggered activation, or any always-running background variant — this is a one-shot CLI invocation only.
- Configuration beyond the `--timeout` flag (e.g. custom message text, disabling multi-display coverage, disabling mouse blocking, disabling sleep prevention, hold-to-quit) — not requested and not included in this spec.
- Distribution/notarization/code-signing for sharing the binary with others — this is a locally-built personal utility.
- Any hardware-level handling of lid-close/physical sleep — display sleep prevention only covers software-driven idle sleep, not a closed lid.
- Startup countdown/delay before locking engages — explicitly decided against in favor of immediate engagement.

## Further Notes

- Accessibility/Input Monitoring permission in macOS is typically granted to the *responsible process* launching the binary (often the terminal app itself, e.g. Terminal.app or iTerm2, rather than the `screen-cleaner` binary specifically, when unsigned/ad-hoc). The first-run permission message should account for this and point the user at whichever app actually needs the grant.
- Because the tool is built and run locally (not downloaded), Gatekeeper quarantine/notarization is not expected to be a blocker; ad-hoc code signing during `swift build` is sufficient for local use.
