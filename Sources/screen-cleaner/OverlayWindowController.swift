import AppKit

private struct ScreenOverlay {
    let window: NSWindow
    let label: NSTextField
}

final class OverlayWindowController {
    private var overlays: [ScreenOverlay] = []

    func showWindows() {
        for screen in NSScreen.screens {
            let window = NSWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false,
                screen: screen
            )
            window.backgroundColor = .black
            window.isOpaque = true
            window.hasShadow = false
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
            window.ignoresMouseEvents = true

            let label = NSTextField(labelWithString: "")
            label.font = .systemFont(ofSize: 28, weight: .medium)
            label.textColor = .white
            label.alignment = .center
            label.isBezeled = false
            label.drawsBackground = false
            label.translatesAutoresizingMaskIntoConstraints = false

            let contentView = NSView(frame: NSRect(origin: .zero, size: screen.frame.size))
            contentView.wantsLayer = true
            contentView.layer?.backgroundColor = NSColor.black.cgColor
            contentView.addSubview(label)
            NSLayoutConstraint.activate([
                label.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
                label.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
                label.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 40),
                label.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -40),
            ])
            window.contentView = contentView

            window.orderFrontRegardless()

            overlays.append(ScreenOverlay(window: window, label: label))
        }
    }

    func setMessage(_ message: String) {
        for overlay in overlays {
            overlay.label.stringValue = message
        }
    }

    func closeWindows() {
        for overlay in overlays {
            overlay.window.orderOut(nil)
        }
        overlays.removeAll()
    }
}
