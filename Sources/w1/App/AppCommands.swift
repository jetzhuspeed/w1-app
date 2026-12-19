import SwiftUI

struct SidebarMenuCommand: View {
    @ObservedObject var state = AppState.shared

    var body: some View {
        Button {
            state.toggleSidebar()
        } label: {
            Label(
                state.sidebarVisible ? "Hide Sidebar" : "Show Sidebar",
                systemImage: "sidebar.left"
            )
        }
        .keyboardShortcut("s", modifiers: [.control, .command])
    }
}

struct HelpMenuCommand: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("w.1 Help") {
            openWindow(id: "help")
        }
        .keyboardShortcut("?", modifiers: .command)
    }
}
