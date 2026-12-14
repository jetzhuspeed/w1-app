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
        .defaultSize(width: 760, height: 640)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Writing") {
                    AppState.shared.newDraft()
                }
                .keyboardShortcut("n", modifiers: .command)
            }
            CommandGroup(replacing: .toolbar) { }
            CommandGroup(replacing: .sidebar) { }
            CommandGroup(after: .sidebar) {
                ViewMenuCommands()
            }
            CommandGroup(replacing: .undoRedo) {
                Button("Undo") {
                    AppState.shared.undoLast()
                }
                .keyboardShortcut("z", modifiers: .command)
                Button("Redo") {
                    AppState.shared.redoLast()
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .saveItem) {
                Button("Save") {
                    AppState.shared.forceSave()
                }
                .keyboardShortcut("s", modifiers: .command)
            }
            CommandMenu("Appearance") {
                Picker("Appearance", selection: Binding(
                    get: { AppState.shared.appearance },
                    set: { AppState.shared.setAppearance($0) }
                )) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                .pickerStyle(.inline)
            }
        }

        Settings {
            SettingsView()
                .environmentObject(AppState.shared)
        }
    }
}