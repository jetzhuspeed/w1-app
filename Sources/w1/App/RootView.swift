import SwiftUI

struct RootView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let colors = EditorColors.resolve(for: colorScheme)
        ZStack(alignment: .top) {
            HStack(spacing: 0) {
                if appState.sidebarVisible {
                    SidebarView()
                        .frame(width: 260)
                        .transition(.move(edge: .leading).combined(with: .opacity))
                    Divider()
                }
                WritingView()
                    .id("writing")
            }
            .animation(.easeOut(duration: 0.18), value: appState.sidebarVisible)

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
        .onAppear {
            AppDelegate.openWindowAction = { id in openWindow(id: id) }
        }
        .frame(minWidth: 480, minHeight: 360)
        .background(Color(nsColor: colors.background))
        .preferredColorScheme(appState.appearance.colorScheme)
        .animation(.easeOut(duration: 0.2), value: appState.topFadeVisible)
        .background {
            if appState.sidebarVisible {
                Button("") {
                    if appState.findVisible {
                        appState.closeFind()
                    } else if !appState.searchQuery.isEmpty || appState.searchRequested {
                        appState.clearSearch()
                    } else {
                        appState.closeSidebar()
                    }
                }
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