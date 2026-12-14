import AppKit
import Combine
import SwiftUI

struct PageEntry {
    let url: URL
    let date: String
    let marked: Bool
    let hasContent: Bool
    let modified: Date
}

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published var appearance: AppearanceMode
    @Published var libraryVisible = false
    @Published var calendarVisible = false
    @Published var saveErrorMessage: String?
    @Published var isFullscreen = false
    @Published var topFadeVisible = false
    @Published var markedCurrent = false
    @Published var currentPageDate = ""

    let configuration = EditorConfiguration()
    let session: DocumentSession
    let autosave: AutosaveCoordinator
    let library = LibraryViewModel()
    private(set) var store: DocumentStore
    private(set) var metadata: PageMetadataStore
    private(set) var pages: [PageEntry] = []

    var todayString: String { PageMetadataStore.dateString(from: Date()) }

    var pastDateLabel: String? {
        guard currentPageDate != todayString,
              let date = PageMetadataStore.date(from: currentPageDate) else { return nil }
        return date.formatted(.dateTime.year().month(.wide).day())
    }

    var pagesByDate: [String: PageEntry] {
        var byDate: [String: PageEntry] = [:]
        for page in pages {
            if let existing = byDate[page.date], existing.modified >= page.modified { continue }
            byDate[page.date] = page
        }
        return byDate
    }

    var markedPages: [PageEntry] {
        pages.filter(\.marked).sorted { $0.date > $1.date }
    }

    var navigableDates: [String] {
        var dates = Set(pages.filter(\.hasContent).map(\.date))
        dates.insert(todayString)
        return dates.sorted()
    }

    private var currentName: String { session.document.fileURL.lastPathComponent }

    private init() {
        let store = DocumentStore(folderURL: WritingFolderStore.resolve())
        self.store = store
        self.metadata = PageMetadataStore(folderURL: store.folderURL)
        let resolvedAppearance = AppStateStore.appearance ?? Self.systemAppearance()
        self.appearance = resolvedAppearance
        AppStateStore.appearance = resolvedAppearance

        var document: WritingDocument?
        if let path = AppStateStore.lastDocumentPath,
           FileManager.default.fileExists(atPath: path),
           let loaded = try? store.read(at: URL(fileURLWithPath: path)) {
            document = loaded
        }
        if document == nil {
            document = try? store.createDocument(named: PageMetadataStore.dateString(from: Date()))
        }
        let resolved = document ?? WritingDocument(
            fileURL: store.folderURL.appendingPathComponent("Untitled.md"),
            content: "",
            lastModified: Date()
        )
        self.session = DocumentSession(document: resolved)

        self.autosave = AutosaveCoordinator(session: session, storeProvider: { store })
        autosave.storeProvider = { [weak self] in self?.store ?? store }
        autosave.onSaved = { [weak self] _ in
            self?.persistState()
            self?.persistPageState()
        }
        autosave.onSaveFailure = { [weak self] message in self?.saveErrorMessage = message }

        rebuildIndex()
        if let last = AppStateStore.lastDocumentPath,
           URL(fileURLWithPath: last).lastPathComponent == currentName,
           let legacy = metadata.record(for: currentName),
           legacy.cursor == 0, legacy.scroll == 0 {
            metadata.update(currentName) {
                $0.cursor = AppStateStore.cursorLocation
                $0.scroll = AppStateStore.scrollY
            }
        }
        let record = metadata.record(for: currentName)
        session.load(
            resolved,
            restoreCursor: record?.cursor ?? AppStateStore.cursorLocation,
            restoreScroll: record.map { CGFloat($0.scroll) } ?? CGFloat(AppStateStore.scrollY)
        )
        session.isAutoNamed = false
        persistState()
    }

    // MARK: - Page index

    static func dateForFile(_ document: WritingDocument) -> String {
        let name = document.fileURL.lastPathComponent
        if let dated = PageMetadataStore.filenameDate(name) { return dated }
        let created = (try? document.fileURL.resourceValues(forKeys: [.creationDateKey]))?
            .creationDate ?? document.lastModified
        return PageMetadataStore.dateString(from: created)
    }

    func rebuildIndex() {
        var entries: [PageEntry] = []
        var added = false
        for document in store.listDocuments() {
            let name = document.fileURL.lastPathComponent
            let record: PageRecord
            if let existing = metadata.record(for: name) {
                record = existing
            } else {
                record = PageRecord(date: Self.dateForFile(document))
                metadata.ensure(name, record: record)
                added = true
            }
            entries.append(PageEntry(
                url: document.fileURL,
                date: record.date,
                marked: record.marked,
                hasContent: !document.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                modified: document.lastModified
            ))
        }
        if added { metadata.save() }
        pages = entries
        markedCurrent = metadata.record(for: currentName)?.marked ?? false
        currentPageDate = metadata.record(for: currentName)?.date ?? Self.dateForFile(session.document)
    }

    // MARK: - Documents

    func newDocument() {
        openToday()
    }

    func openDocument(at url: URL) {
        guard url != session.document.fileURL else {
            closeOverlays()
            return
        }
        // A page switch must never race an unsaved buffer.
        guard autosave.saveNow() else { return }
        persistPageState()
        do {
            let document = try store.read(at: url)
            loadSession(document)
            persistState()
            closeOverlays()
            if libraryVisible { library.refresh(store: store) }
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }

    private func loadSession(_ document: WritingDocument) {
        let record = metadata.record(for: document.fileURL.lastPathComponent)
        session.load(
            document,
            restoreCursor: record?.cursor,
            restoreScroll: record.map { CGFloat($0.scroll) }
        )
        session.isAutoNamed = false
        currentPageDate = record?.date ?? Self.dateForFile(document)
        markedCurrent = record?.marked ?? false
    }

    // MARK: - Daily pages

    func openPage(date: String) {
        if let entry = pagesByDate[date] {
            openDocument(at: entry.url)
        } else if date == todayString {
            openToday()
        }
    }

    func openToday() {
        if let entry = pagesByDate[todayString] {
            openDocument(at: entry.url)
            return
        }
        guard autosave.saveNow() else { return }
        persistPageState()
        do {
            let document = try store.createDocument(named: todayString)
            metadata.ensure(document.fileURL.lastPathComponent, record: PageRecord(date: todayString))
            metadata.save()
            rebuildIndex()
            loadSession(document)
            persistState()
            closeOverlays()
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }

    func previousPage() {
        stepPage(-1)
    }

    func nextPage() {
        stepPage(1)
    }

    private func stepPage(_ delta: Int) {
        let dates = navigableDates
        guard let index = dates.firstIndex(of: currentPageDate) else { return }
        let target = index + delta
        guard dates.indices.contains(target) else { return }
        openPage(date: dates[target])
    }

    // MARK: - Marking

    func toggleMark() {
        metadata.update(currentName) { $0.marked.toggle() }
        rebuildIndex()
    }

    // MARK: - Overlays

    func toggleLibrary() {
        libraryVisible.toggle()
        if libraryVisible {
            calendarVisible = false
            library.refresh(store: store)
        }
    }

    func closeLibrary() {
        libraryVisible = false
    }

    func toggleCalendar() {
        calendarVisible.toggle()
        if calendarVisible {
            libraryVisible = false
            rebuildIndex()
        }
    }

    func closeOverlays() {
        libraryVisible = false
        calendarVisible = false
    }

    // MARK: - Appearance

    static func systemAppearance() -> AppearanceMode {
        // NSApp.effectiveAppearance is not settled this early in launch.
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark" ? .dark : .light
    }

    func setAppearance(_ mode: AppearanceMode) {
        appearance = mode
        AppStateStore.appearance = mode
    }

    // MARK: - Writing Folder

    func changeWritingFolder(to url: URL) {
        guard autosave.saveNow() else { return }
        store = DocumentStore(folderURL: url)
        metadata = PageMetadataStore(folderURL: url)
        AppStateStore.writingFolderPath = url.path
        rebuildIndex()
        if let entry = pagesByDate[todayString] {
            if let loaded = try? store.read(at: entry.url) { loadSession(loaded) }
        } else if let first = pages.first, let loaded = try? store.read(at: first.url) {
            loadSession(loaded)
        } else if let created = try? store.createDocument(named: todayString) {
            metadata.ensure(created.fileURL.lastPathComponent, record: PageRecord(date: todayString))
            metadata.save()
            rebuildIndex()
            loadSession(created)
        }
        persistState()
        if libraryVisible { library.refresh(store: store) }
    }

    // MARK: - Lifecycle

    func forceSaveAndPersist() {
        autosave.saveNow()
        persistState()
        persistPageState()
    }

    func persistState() {
        AppStateStore.lastDocumentPath = session.document.fileURL.path
        AppStateStore.cursorLocation = session.cursorLocation
        AppStateStore.scrollY = Double(session.scrollY)
    }

    func persistPageState() {
        metadata.update(currentName) {
            $0.cursor = session.cursorLocation
            $0.scroll = Double(session.scrollY)
        }
    }
}