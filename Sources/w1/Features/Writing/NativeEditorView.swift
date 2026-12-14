import AppKit
import SwiftUI

struct NativeEditorView: NSViewRepresentable {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme

    func makeCoordinator() -> EditorCoordinator {
        EditorCoordinator(appState: appState)
    }

    func makeNSView(context: Context) -> NSScrollView {
        context.coordinator.makeScrollView()
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let colors = EditorColors.resolve(for: colorScheme)
        context.coordinator.applyAppearance(colors: colors, configuration: appState.configuration)
        context.coordinator.syncDocumentIfNeeded()
        context.coordinator.refreshBottomInset()
        if !appState.libraryVisible {
            context.coordinator.focusEditor()
        }
    }
}