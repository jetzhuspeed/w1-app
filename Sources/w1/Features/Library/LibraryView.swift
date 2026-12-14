import SwiftUI

struct LibraryView: View {
    @EnvironmentObject var appState: AppState
    @ObservedObject var library: LibraryViewModel

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                ForEach(library.groups) { group in
                    Text(group.label.uppercased())
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .padding(.top, 16)
                        .padding(.bottom, 4)
                        .padding(.horizontal, 16)

                    ForEach(group.items) { item in
                        LibraryRow(
                            item: item,
                            isSelected: item.fileURL == appState.session.document.fileURL
                        ) {
                            appState.openDocument(at: item.fileURL)
                        }
                    }
                }
            }
            .padding(.vertical, 24)
        }
        .scrollIndicators(.automatic)
        .onAppear {
            library.refresh(store: appState.store)
        }
    }
}

private struct LibraryRow: View {
    let item: LibraryItem
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(item.title)
                .font(.system(size: 13))
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(isSelected ? .primary : .secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.primary.opacity(backgroundOpacity))
                )
                .padding(.horizontal, 8)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }

    private var backgroundOpacity: Double {
        if isSelected { return 0.08 }
        if isHovered { return 0.04 }
        return 0
    }
}