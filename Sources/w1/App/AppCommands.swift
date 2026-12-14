import SwiftUI

struct SidebarMenuCommand: View {
    @ObservedObject var state = AppState.shared

    var body: some View {
        Button(state.sidebarVisible ? "Hide Sidebar" : "Show Sidebar") {
            state.toggleSidebar()
        }
        .keyboardShortcut("s", modifiers: [.control, .command])
    }
}

struct FullScreenMenuCommand: View {
    @ObservedObject var state = AppState.shared

    var body: some View {
        Button(state.isFullscreen ? "Exit Full Screen" : "Enter Full Screen") {
            (NSApp.keyWindow ?? NSApp.windows.first)?.toggleFullScreen(nil)
        }
        .keyboardShortcut("f", modifiers: [.control, .command])
    }
}