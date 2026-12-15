import SwiftUI

struct WritingView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        let colors = EditorColors.resolve(for: colorScheme)
        GeometryReader { geometry in
            let config = appState.configuration
            let column = min(
                appState.scriptContext.columnWidth(appState.configuration.fontSize),
                max(280, geometry.size.width - config.minimumMargin * 2)
            )
            let width = min(column + config.clickSlack * 2, geometry.size.width)
            NativeEditorView()
                .frame(width: width)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(nsColor: colors.background))
    }
}