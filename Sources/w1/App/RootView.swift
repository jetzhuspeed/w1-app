import SwiftUI

struct RootView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        let colors = EditorColors.resolve(for: colorScheme)
        ZStack(alignment: .topTrailing) {
        ZStack(alignment: .top) {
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
            .animation(.easeOut(duration: 0.18), value: appState.libraryVisible)

            if appState.topFadeVisible {
                LinearGradient(
                    colors: [Color(nsColor: colors.background), Color(nsColor: colors.background).opacity(0)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: appState.configuration.fullscreenFadeHeight)
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }

            if appState.calendarVisible {
                CalendarView()
                    .padding(16)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(minWidth: 480, minHeight: 360)
        .background(Color(nsColor: colors.background))
        .preferredColorScheme(appState.appearance.colorScheme)
        .animation(.easeOut(duration: 0.2), value: appState.topFadeVisible)
        .animation(.easeOut(duration: 0.18), value: appState.calendarVisible)
        .background {
            if appState.libraryVisible || appState.calendarVisible {
                Button("") { appState.closeOverlays() }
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