import SwiftUI

struct ViewMenuCommands: View {
    @ObservedObject var state = AppState.shared

    var body: some View {
        Button(state.sidebarVisible ? "Hide Sidebar" : "Show Sidebar") {
            state.toggleSidebar()
        }
        .keyboardShortcut("s", modifiers: [.control, .command])

        Button("Your Writing") {
            state.toggleSidebar()
        }
        .keyboardShortcut("o", modifiers: .command)

        Divider()

        Button("Find…") {
            state.showFindBar()
        }
        .keyboardShortcut("f", modifiers: .command)

        Button("Search All Pages…") {
            state.beginGlobalSearch()
        }
        .keyboardShortcut("f", modifiers: [.command, .shift])
    }
}