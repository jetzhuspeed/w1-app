import SwiftUI

struct WritingView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        let colors = EditorColors.resolve(for: colorScheme)
        NativeEditorView()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: colors.background))
    }
}