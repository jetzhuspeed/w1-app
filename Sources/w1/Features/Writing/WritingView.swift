import SwiftUI

struct WritingView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        let colors = EditorColors.resolve(for: colorScheme)
        GeometryReader { geometry in
            let config = appState.configuration
            let width = min(
                appState.scriptContext.columnWidth(appState.configuration.fontSize),
                max(280, geometry.size.width - config.minimumMargin * 2)
            )
            NativeEditorView()
                .frame(width: width)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(nsColor: colors.background))
    }
}