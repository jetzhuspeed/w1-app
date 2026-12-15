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

            FindFieldView(ink: colors.text, focusedUnderline: colors.text.withAlphaComponent(0.28), selection: colors.selection)
                .frame(height: 22)
                .accessibilityLabel(Text("Find"))

            Text(appState.findCountLabel)
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(ink.opacity(0.5))
                .fixedSize()
                .animation(.easeOut(duration: 0.12), value: appState.findCountLabel)

            FindIconButton(symbol: "chevron.up", label: "Previous Match", ink: ink, disabled: appState.findMatches.isEmpty) {
                appState.findPrevious()
            }
            FindIconButton(symbol: "chevron.down", label: "Next Match", ink: ink, disabled: appState.findMatches.isEmpty) {
                appState.findNext()
            }
            FindIconButton(symbol: "xmark", label: "Close Find", ink: ink) {
                appState.closeFind()
            }
        }
        .padding(.vertical, 6)
    }
}

private struct FindIconButton: View {
    let symbol: String
    let label: String
    let ink: Color
    var disabled: Bool = false
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .medium))
                .frame(width: 18, height: 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(ink.opacity(disabled ? 0.22 : (hovered ? 0.9 : 0.55)))
        .disabled(disabled)
        .onHover { hovered = $0 }
        .help(Text(LocalizedStringKey(label)))
        .accessibilityLabel(Text(LocalizedStringKey(label)))
    }
}
