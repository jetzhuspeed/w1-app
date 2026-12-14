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

        Button {
            state.showFindBar()
        } label: {
            Label("Find…", systemImage: "magnifyingglass")
        }
        .keyboardShortcut("f", modifiers: .command)

        Button {
            state.beginGlobalSearch()
        } label: {
            Label("Search All Pages…", systemImage: "doc.text.magnifyingglass")
        }
        .keyboardShortcut("f", modifiers: [.command, .shift])
    }
}