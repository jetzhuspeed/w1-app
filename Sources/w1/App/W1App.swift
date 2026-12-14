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
            CommandGroup(replacing: .appInfo) { }
            CommandGroup(replacing: .appSettings) {
                Button("About w.1") {
                    NSApp.orderFrontStandardAboutPanel(nil)
                }
            }
            CommandGroup(replacing: .newItem) {
                Button("New Writing") {
                    AppState.shared.newDraft()
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("Your Writing") {
                    AppState.shared.openYourWriting()
                }
                .keyboardShortcut("o", modifiers: .command)

                Button {
                    AppState.shared.beginGlobalSearch()
                } label: {
                    Label("Search All Pages…", systemImage: "doc.text.magnifyingglass")
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .saveItem) {
                Button("Save") {
                    AppState.shared.forceSave()
                }
                .keyboardShortcut("s", modifiers: .command)

                Divider()

                Button("Close Window") {
                    NSApp.keyWindow?.performClose(nil)
                }
                .keyboardShortcut("w", modifiers: .command)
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
            CommandGroup(replacing: .textEditing) {
                Button {
                    AppState.shared.showFindBar()
                } label: {
                    Label("Find…", systemImage: "magnifyingglass")
                }
                .keyboardShortcut("f", modifiers: .command)
            }
            CommandGroup(replacing: .sidebar) {
                SidebarMenuCommand()
                Divider()
                FullScreenMenuCommand()
            }
        }

        Settings {
            SettingsView()
                .environmentObject(AppState.shared)
        }
    }
}