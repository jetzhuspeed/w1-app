import SwiftUI

struct WritingView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        let colors = EditorColors.resolve(for: colorScheme)
        GeometryReader { geometry in
            let config = appState.configuration
            let width = min(
                config.writingWidth,
                max(280, geometry.size.width - config.minimumMargin * 2)
            )
            NativeEditorView()
                .frame(width: width)
                .overlay(alignment: .topLeading) {
                    if let label = appState.pastDateLabel {
                        Text(label)
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                            .padding(.top, 30)
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(nsColor: colors.background))
    }
}