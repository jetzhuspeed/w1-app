import SwiftUI

struct RootView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        let colors = EditorColors.resolve(for: colorScheme)
        HStack(spacing: 0) {
            if appState.libraryVisible {
                LibraryView(library: appState.library)
                    .frame(width: 250)
                    .transition(.move(edge: .leading).combined(with: .opacity))
                Divider()
            }
            WritingView()
                .id("writing")
        }
        .frame(minWidth: 560, minHeight: 400)
        .background(Color(nsColor: colors.background))
        .animation(.easeOut(duration: 0.18), value: appState.libraryVisible)
        .preferredColorScheme(appState.appearance.colorScheme)
        .background {
            if appState.libraryVisible {
                Button("") { appState.closeLibrary() }
                    .keyboardShortcut(.cancelAction)
                    .opacity(0)
                    .allowsHitTesting(false)
            }
        }
        .alert(
            "Writing could not be saved",
            isPresented: Binding(
                get: { appState.saveErrorMessage != nil },
                set: { if !$0 { appState.saveErrorMessage = nil } }
            )
        ) {
            Button("OK") { appState.saveErrorMessage = nil }
        } message: {
            Text(appState.saveErrorMessage ?? "")
        }
    }
}