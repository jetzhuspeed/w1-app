import SwiftUI

@main
struct W1App: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        NSWindow.allowsAutomaticWindowTabbing = false
        // Must precede the first AppState access: SwiftUI evaluates `body`
        // before applicationWillFinishLaunching, and the sandbox folder grant
        // has to be in place before the store resolves its folder.
        AppDelegate.exitIfAnotherInstanceRunning()
        SandboxFolderAccess.prepareAtLaunch()
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            RootView()
                .environmentObject(AppState.shared)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 760, height: 640)
        .commands {
            CommandGroup(replacing: .appInfo) { }
            CommandGroup(replacing: .appSettings) {
                Button {
                    NSApp.orderFrontStandardAboutPanel(nil)
                } label: {
                    Label {
                        Text("About w.1")
                    } icon: {
                        Image(nsImage: NSApp.applicationIconImage)
                    }
                }
            }
            CommandGroup(replacing: .newItem) {
                Button {
                    AppState.shared.newDraft()
                } label: {
                    Label("New Writing", systemImage: "square.and.pencil")
                }
                .keyboardShortcut("n", modifiers: .command)

                Button {
                    AppState.shared.openYourWriting()
                } label: {
                    Label("Your Writing", systemImage: "list.bullet")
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
                    AppState.shared.openFind()
                } label: {
                    Label("Find…", systemImage: "magnifyingglass")
                }
                .keyboardShortcut("f", modifiers: .command)
            }
            CommandGroup(replacing: .help) {
                HelpMenuCommand()
            }
            CommandGroup(replacing: .sidebar) {
                SidebarMenuCommand()
            }
        }

        Settings {
            SettingsView()
                .environmentObject(AppState.shared)
        }

        Window("w.1 Help", id: "help") {
            HelpView()
                .environmentObject(AppState.shared)
        }
        .defaultSize(width: 680, height: 760)
    }
}