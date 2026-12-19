import SwiftUI

struct SidebarView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme
    @FocusState private var searchFocused: Bool

    private var colors: EditorColors { EditorColors.resolve(for: colorScheme) }

    private var query: String {
        appState.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var filteredPages: [PageInfo] {
        let base = appState.pages.filter { !$0.isEmpty }
        guard !query.isEmpty else { return base }
        let needle = query.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        return base.filter {
            $0.content.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
                .contains(needle)
        }
    }

    private var favoritePages: [PageInfo] {
        filteredPages.filter { appState.isFavorite($0) }
    }

    private var groups: [(date: String, pages: [PageInfo])] {
        var dates = Set(filteredPages.map(\.date))
        if appState.session.isDraft { dates.insert(appState.session.draftDate) }
        return dates.sorted(by: >).map { date in
            (date, filteredPages.filter { $0.date == date })
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Spacer()
                SidebarNewButton()
                SidebarCloseButton()
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 2)

            if appState.searchRequested || !query.isEmpty {
                TextField("Search all pages", text: $appState.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .focused($searchFocused)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                Divider()
            }

            if !appState.folderAccessible {
                Text("Can't read the writing folder. Choose another in Settings.")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    if !favoritePages.isEmpty {
                        Text("Favorites")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.tertiary)
                            .padding(.top, 16)
                            .padding(.bottom, 4)
                            .padding(.horizontal, 16)

                        // Distinct id space from the date groups: LazyVStack renders
                        // duplicate Identifiable ids across ForEachs as empty space.
                        ForEach(favoritePages, id: \.url.lastPathComponent) { page in
                            row(for: page)
                        }
                    }

                    ForEach(groups, id: \.date) { group in
                        Text(PageLibrary.groupTitle(for: group.date))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.tertiary)
                            .padding(.top, 16)
                            .padding(.bottom, 4)
                            .padding(.horizontal, 16)

                        if appState.session.isDraft && group.date == appState.session.draftDate {
                            DraftPlaceholderRow(session: appState.session, query: query)
                        }

                        ForEach(group.pages) { page in
                            row(for: page)
                        }
                    }
                }
                .padding(.vertical, 12)
            }
        }
        .onAppear {
            appState.refreshPages()
            if appState.searchRequested { searchFocused = true }
        }
        .onChange(of: appState.searchRequested) { requested in
            if requested { searchFocused = true }
        }
    }

    private func row(for page: PageInfo) -> some View {
        SidebarRow(page: page, query: query, colors: colors) {
            appState.openPage(page)
        } onDelete: {
            appState.deletePage(page)
        }
    }
}

private struct SidebarRow: View {
    let page: PageInfo
    let query: String
    let colors: EditorColors
    let action: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false
    @EnvironmentObject var appState: AppState

    private var isSelected: Bool {
        !appState.session.isDraft && page.url == appState.session.document.fileURL
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(page.title.text.isEmpty ? " " : page.title.text)
                    .font(.system(size: 13, weight: page.title.isFormal ? .semibold : .regular))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .foregroundStyle(isSelected ? .primary : .secondary)
                Text(previewText)
                    .font(.system(size: 11))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.primary.opacity(isSelected ? 0.08 : (isHovered ? 0.04 : 0)))
            )
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .contextMenu {
            if appState.isFavorite(page) {
                Button("Remove from Favorites") { appState.toggleFavorite(page) }
            } else {
                Button("Add to Favorites") { appState.toggleFavorite(page) }
            }
            Button("Move to Trash", action: onDelete)
        }
    }

    private var previewText: AttributedString {
        let source = query.isEmpty ? page.preview : snippet
        var attributed = AttributedString(source)
        guard !query.isEmpty else { return attributed }
        let folded = source.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        let needle = query.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        var searchStart = folded.startIndex
        while let range = folded.range(of: needle, range: searchStart..<folded.endIndex) {
            let distance = folded.distance(from: folded.startIndex, to: range.lowerBound)
            let length = folded.distance(from: range.lowerBound, to: range.upperBound)
            let chars = attributed.characters
            if let start = chars.index(chars.startIndex, offsetBy: distance, limitedBy: chars.endIndex),
               let end = chars.index(start, offsetBy: length, limitedBy: chars.endIndex) {
                attributed[start..<end].backgroundColor = Color(nsColor: colors.selection)
            }
            searchStart = range.upperBound
        }
        return attributed
    }

    private var snippet: String {
        let folded = page.content.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        let needle = query.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        guard let range = folded.range(of: needle) else { return page.preview }
        let distance = folded.distance(from: folded.startIndex, to: range.lowerBound)
        let start = page.content.index(page.content.startIndex, offsetBy: max(0, distance - 24))
        let end = page.content.index(start, offsetBy: min(90, page.content.distance(from: start, to: page.content.endIndex)))
        var text = String(page.content[start..<end])
        if start > page.content.startIndex { text = "…" + text }
        return text.replacingOccurrences(of: "\n", with: " ")
    }
}

private struct DraftPlaceholderRow: View {
    // Observes the session directly so the row disappears on the first keystroke,
    // without waiting for an AppState publish (autosave).
    @ObservedObject var session: DocumentSession
    let query: String

    var body: some View {
        if query.isEmpty && session.isDraft &&
            session.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            // Same two-line metrics as SidebarRow so the highlight block matches real rows' height.
            VStack(alignment: .leading, spacing: 2) {
                Text("New Writing")
                    .font(.system(size: 13))
                    .lineLimit(1)
                    .foregroundStyle(.tertiary)
                Text(" ")
                    .font(.system(size: 11))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.primary.opacity(0.08))
            )
            .padding(.horizontal, 8)
            .accessibilityLabel("New Writing")
        }
    }
}

private struct SidebarNewButton: View {
    @EnvironmentObject var appState: AppState
    @State private var isHovered = false

    var body: some View {
        Button {
            appState.newDraft()
        } label: {
            Image(systemName: "square.and.pencil")
                .font(.system(size: 13, weight: .light))
                // Align the pencil's square body with sidebar.left's rectangle; the tip extends above.
                .offset(y: -1.125)
                .foregroundStyle(isHovered ? .secondary : .tertiary)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.primary.opacity(isHovered ? 0.06 : 0))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("New Writing (⌘N)")
        .accessibilityLabel("New Writing")
    }
}

private struct SidebarCloseButton: View {
    @EnvironmentObject var appState: AppState
    @State private var isHovered = false

    var body: some View {
        Button {
            appState.closeSidebar()
        } label: {
            Image(systemName: "sidebar.left")
                .font(.system(size: 13, weight: .light))
                .foregroundStyle(isHovered ? .secondary : .tertiary)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.primary.opacity(isHovered ? 0.06 : 0))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("Hide Sidebar (⌃⌘S)")
        .accessibilityLabel("Hide Sidebar")
    }
}
