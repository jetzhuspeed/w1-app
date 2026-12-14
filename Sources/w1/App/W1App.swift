import SwiftUI

@main
struct W1App: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(AppState.shared)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1080, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Writing") {
                    AppState.shared.newDocument()
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("Your Writing") {
                    AppState.shared.toggleLibrary()
                }
                .keyboardShortcut("o", modifiers: .command)
            }
            CommandGroup(replacing: .toolbar) { }
            CommandGroup(replacing: .sidebar) { }
            CommandMenu("Appearance") {
                Picker("Appearance", selection: Binding(
                    get: { AppState.shared.appearance },
                    set: { AppState.shared.setAppearance($0) }
                )) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
            }
        }

        Settings {
            SettingsView()
                .environmentObject(AppState.shared)
        }
    }
}