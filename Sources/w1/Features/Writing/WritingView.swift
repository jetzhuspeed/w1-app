import SwiftUI

struct WritingView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        let colors = EditorColors.resolve(for: colorScheme)
        GeometryReader { geometry in
            let column = EditorConfiguration.columnWidth(
                in: geometry.size.width,
                context: appState.scriptContext,
                fontSize: appState.configuration.fontSize
            )
            ZStack(alignment: .top) {
                NativeEditorView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if appState.findVisible {
                    FindBarView()
                        .padding(.horizontal, (geometry.size.width - column) / 2)
                        .padding(.top, 26)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: colors.background))
            .animation(.easeOut(duration: 0.15), value: appState.findVisible)
        }
    }
}