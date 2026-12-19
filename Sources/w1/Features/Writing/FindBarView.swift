import SwiftUI

/// A quiet, column-aligned find strip living in the page's top whitespace.
/// It borrows the writing palette and serif voice instead of system chrome.
struct FindBarView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme

    private var colors: EditorColors { EditorColors.resolve(for: colorScheme) }

    var body: some View {
        let ink = Color(nsColor: colors.text)
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12))
                .foregroundStyle(ink.opacity(0.45))
                .accessibilityHidden(true)
                .background(BarCursorShield())

            FindFieldView(ink: colors.text, focusedUnderline: colors.text.withAlphaComponent(0.28), selection: colors.selection)
                .frame(height: 22)
                .accessibilityLabel(Text("Find"))

            Text(appState.findCountLabel)
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(ink.opacity(0.5))
                .fixedSize()
                .animation(.easeOut(duration: 0.12), value: appState.findCountLabel)
                .background(BarCursorShield())

            FindIconButton(symbol: "chevron.up", label: "Previous Match", ink: colors.text, disabled: appState.findMatches.isEmpty) {
                appState.findPrevious()
            }
            .frame(width: 18, height: 18)
            FindIconButton(symbol: "chevron.down", label: "Next Match", ink: colors.text, disabled: appState.findMatches.isEmpty) {
                appState.findNext()
            }
            .frame(width: 18, height: 18)
            FindIconButton(symbol: "xmark", label: "Close Find", ink: colors.text) {
                appState.closeFind()
            }
            .frame(width: 18, height: 18)
        }
        .padding(.vertical, 6)
        .onAppear {
            DispatchQueue.main.async {
                if let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible }),
                   let content = window.contentView {
                    window.invalidateCursorRects(for: content)
                }
            }
        }
    }
}

/// AppKit button so the pointing-hand cursor rect wins over the text view's
/// I-beam rect; SwiftUI plain buttons provide no cursor rect at all.
private struct FindIconButton: NSViewRepresentable {
    let symbol: String
    let label: String
    let ink: NSColor
    var disabled: Bool = false
    let action: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(action: action) }

    func makeNSView(context: Context) -> NSButton {
        let button = ArrowCursorButton()
        button.isBordered = false
        button.bezelStyle = .regularSquare
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleProportionallyDown
        button.target = context.coordinator
        button.action = #selector(Coordinator.fire)
        button.setButtonType(.momentaryChange)
        button.toolTip = label
        button.setAccessibilityLabel(label)
        let tracking = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: context.coordinator, userInfo: nil)
        button.addTrackingArea(tracking)
        context.coordinator.button = button
        DispatchQueue.main.async {
            button.window?.invalidateCursorRects(for: button)
        }
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.action = action
        context.coordinator.disabled = disabled
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        image?.isTemplate = true
        button.image = image
        button.contentTintColor = ink
        button.isEnabled = !disabled
        button.alphaValue = disabled ? 0.22 : (context.coordinator.hovered ? 0.9 : 0.55)
    }

    final class Coordinator: NSObject {
        var action: () -> Void
        var disabled = false
        var hovered = false
        weak var button: NSButton?

        init(action: @escaping () -> Void) { self.action = action }

        @objc func fire() { action() }

        @objc func mouseEntered(with event: NSEvent) {
            hovered = true
            guard let button, !disabled else { return }
            button.alphaValue = 0.9
        }

        @objc func mouseExited(with event: NSEvent) {
            hovered = false
            guard let button else { return }
            button.alphaValue = disabled ? 0.22 : 0.55
        }
    }
}

/// Match the system default arrow over bar controls; borderless NSButton
/// installs no cursor rect of its own.
private final class ArrowCursorButton: NSButton {
    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .arrow)
    }
}

/// Arrow-cursor shield for the bar's non-interactive regions; the field and
/// buttons sit above it and keep their own I-beam / pointing-hand rects.
private struct BarCursorShield: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = ShieldView()
        DispatchQueue.main.async {
            view.window?.invalidateCursorRects(for: view)
        }
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class ShieldView: NSView {
        override func resetCursorRects() {
            addCursorRect(bounds, cursor: .arrow)
        }
    }
}
