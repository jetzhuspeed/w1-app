import SwiftUI
import AppKit

/// Borderless NSTextField does not install an I-beam cursor rect; add it.
final class IBeamCursorTextField: NSTextField {
    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .iBeam)
    }
}

/// AppKit search field so focus and Return/Shift+Return/Escape stay
/// deterministic; SwiftUI TextField resets firstResponder on binding updates.
struct FindFieldView: NSViewRepresentable {
    @EnvironmentObject var appState: AppState
    let ink: NSColor
    let focusedUnderline: NSColor
    let selection: NSColor

    func makeCoordinator() -> Coordinator { Coordinator(appState: appState) }

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        container.wantsLayer = true
        let field = IBeamCursorTextField()
        field.isBezeled = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = NSFont(descriptor: NSFont.systemFont(ofSize: 16.5).fontDescriptor.withDesign(.serif)!, size: 16.5) ?? NSFont.systemFont(ofSize: 16.5)
        field.textColor = ink
        field.placeholderAttributedString = NSAttributedString(
            string: "", attributes: [.foregroundColor: ink.withAlphaComponent(0.4)]
        )
        field.delegate = context.coordinator
        field.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(field)
        NSLayoutConstraint.activate([
            field.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            field.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            field.topAnchor.constraint(equalTo: container.topAnchor),
            field.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -2),
        ])
        let underline = NSView()
        underline.wantsLayer = true
        underline.layer?.backgroundColor = focusedUnderline.cgColor
        underline.alphaValue = 0
        underline.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(underline)
        NSLayoutConstraint.activate([
            underline.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            underline.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            underline.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            underline.heightAnchor.constraint(equalToConstant: 1),
        ])
        context.coordinator.underlineView = underline
        context.coordinator.selectionColor = selection
        context.coordinator.container = container
        context.coordinator.field = field
        // Focus as soon as the field exists; open-time retries may precede
        // SwiftUI installing the overlay.
        DispatchQueue.main.async {
            field.window?.makeFirstResponder(field)
        }
        return container
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard let field = context.coordinator.field else { return }
        field.textColor = ink
        field.font = NSFont(descriptor: NSFont.systemFont(ofSize: 16.5).fontDescriptor.withDesign(.serif)!, size: 16.5) ?? NSFont.systemFont(ofSize: 16.5)
        if field.stringValue != appState.findQuery {
            if let editor = field.currentEditor() as? NSTextView, editor.hasMarkedText() {
                return // never interrupt IME composition
            }
            if let editor = field.currentEditor(), field.window?.firstResponder === editor {
                // Keep the live field editor; replacing stringValue aborts it.
                editor.string = appState.findQuery
            } else {
                field.stringValue = appState.findQuery
                DispatchQueue.main.async { [weak field] in
                    guard let field, self.appState.findVisible,
                          let window = field.window else { return }
                    window.makeFirstResponder(field)
                }
            }
        }
        context.coordinator.underlineView?.layer?.backgroundColor = focusedUnderline.cgColor
        context.coordinator.selectionColor = selection
        context.coordinator.inkColor = ink
        if let editor = field.currentEditor() as? NSTextView {
            editor.selectedTextAttributes = [.backgroundColor: selection]
            editor.insertionPointColor = ink
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        let appState: AppState
        weak var field: NSTextField?
        weak var container: NSView?
        weak var underlineView: NSView?
        var selectionColor: NSColor = .selectedTextBackgroundColor
        var inkColor: NSColor = .textColor

        init(appState: AppState) { self.appState = appState }

        func controlTextDidChange(_ obj: Notification) {
            guard let field else { return }
            appState.findQuery = field.stringValue
            appState.refreshFindMatches(resetIndex: true)
        }

        func controlTextDidBeginEditing(_ obj: Notification) {
            underlineView?.alphaValue = 1
            ((obj.object as? NSTextField)?.currentEditor() as? NSTextView)?.selectedTextAttributes =
                [.backgroundColor: selectionColor]
        }

        func controlTextDidEndEditing(_ obj: Notification) {
            underlineView?.alphaValue = 0
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            #if DEBUG
            CaretTextView.caretLog.append("cmd=\(commandSelector) shift=\(NSApp.currentEvent?.modifierFlags.contains(.shift) ?? false)")
            #endif
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                if NSApp.currentEvent?.modifierFlags.contains(.shift) == true {
                    appState.findPrevious()
                } else {
                    appState.findNext()
                }
                return true
            }
            if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
                appState.closeFind()
                return true
            }
            return false
        }
    }
}
