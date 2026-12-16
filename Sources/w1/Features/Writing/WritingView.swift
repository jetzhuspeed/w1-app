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
                if appState.topFadeVisible {
                    LinearGradient(
                        colors: [Color(nsColor: colors.background), Color(nsColor: colors.background).opacity(0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: appState.configuration.fullscreenFadeHeight)
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
                if appState.findVisible {
                    // Opaque paper strip so scrolled text never shows above
                    // or through the bar; the bar stays visually on top.
                    FindBarView()
                        .padding(.top, 26)
                        .padding(.bottom, 10)
                        .frame(maxWidth: .infinity)
                        .background(Color(nsColor: colors.background))
                        .padding(.horizontal, (geometry.size.width - column) / 2)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: colors.background))
            .animation(.easeOut(duration: 0.15), value: appState.findVisible)
        }
    }
}