# screen-cleaner

A macOS command-line utility that blacks out every connected display and blocks
all keyboard/mouse/trackpad input — including reserved system shortcuts like
Cmd+Tab, Spotlight, Mission Control, and media keys — so you can wipe down your
screen and keyboard without triggering anything. Press **Ctrl+Q** to exit, or
let the 5-minute safety timeout do it for you.

See [docs/screen-cleaner-spec.md](docs/screen-cleaner-spec.md) for the full spec.

## Requirements

- macOS 13 (Ventura) or later
- Xcode command line tools / Swift toolchain (`swift --version` should work)

## Build

```sh
swift build -c release
```

The binary is produced at `.build/release/screen-cleaner`.

## Install

Copy (or symlink) the built binary onto your `PATH`:

```sh
sudo cp .build/release/screen-cleaner /usr/local/bin/screen-cleaner
```

or, to keep it updated as you rebuild:

```sh
sudo ln -sf "$(pwd)/.build/release/screen-cleaner" /usr/local/bin/screen-cleaner
```

## Grant permissions (one-time)

screen-cleaner needs **Accessibility** and **Input Monitoring** permission to
block input system-wide. Because it's launched from a terminal, macOS records
the grant against the terminal app itself (e.g. Terminal.app or iTerm2), not
against `screen-cleaner`.

1. Open **System Settings → Privacy & Security → Accessibility** and enable
   your terminal app (add it with "+" if it isn't listed).
2. Open **System Settings → Privacy & Security → Input Monitoring** and enable
   the same app.
3. Run `screen-cleaner`. If permission is still missing, it will print these
   instructions and exit without locking anything.

## Usage

```sh
screen-cleaner                  # 5-minute session (default)
screen-cleaner --timeout 600    # override the session length, in seconds
```

While active:
- All connected displays go black with a centered status message.
- Keyboard, mouse, and trackpad input is blocked, and the cursor is hidden.
- Press **Ctrl+Q** at any time to exit immediately.
- With 30 seconds left, a countdown warning appears — press **spacebar** to
  reset the session back to its full duration.
- If nothing happens for the last 30 seconds, the session exits on its own.

## Run the tests

```sh
swift test
```

Only the session state machine (`ScreenCleanerCore`) has automated tests — it's
the pure, OS-independent seam. The AppKit/CGEventTap/IOKit adapters are thin
wrappers around unmockable system APIs and are verified by hand on real
hardware instead.
