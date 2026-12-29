import AppKit
import Combine
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published var appearance: AppearanceMode
    @Published var sidebarVisible = false
    @Published var searchQuery = ""
    @Published var searchRequested = false
    @Published var saveErrorMessage: String?
    @Published var isFullscreen = false
    @Published var topFadeVisible = false
    @Published var pages: [PageInfo] = []
    @Published private(set) var favoritePageNames: [String] = AppStateStore.favoritePageNames
    @Published var dayStartHour: Int
    @Published var scriptContext: ScriptContext = .latin
    @Published var folderAccessible = true
    @Published var textSize: Int
    @Published var lineSpacingPreset: LineSpacingPreset

    var configuration: EditorConfiguration {
        EditorConfiguration(fontSize: CGFloat(textSize), spacingFactor: lineSpacingPreset.factor)
    }
    let textUndoManager = UndoManager()
    private var trashUndoStack: [(original: URL, trash: URL, content: String)] = []
    private var trashRedoStack: [(original: URL, trash: URL, content: String)] = []
    let session: DocumentSession
    let autosave: AutosaveCoordinator
    private(set) var store: DocumentStore
    private var watcher: FileWatcher?
    private var fileWatcher: FileWatcher?
    private var refreshWorkItem: DispatchWorkItem?
    private var lastKeystroke: Date?
    private var lastActiveLogicalDate: String

    var todayLogical: String {
        LogicalDay.logicalDate(from: Date(), startHour: dayStartHour)
    }

    var todayPages: [PageInfo] {
        pages.filter { $0.date == todayLogical }
    }

    private init() {
        let resolvedFolder = SandboxFolderAccess.launchFolder ?? WritingFolderStore.resolve()
        let store = DocumentStore(folderURL: resolvedFolder, createIfMissing: resolvedFolder == WritingFolderStore.defaultURL)
        self.store = store
        let resolvedAppearance = AppStateStore.appearance ?? Self.systemAppearance()
        self.appearance = resolvedAppearance
        AppStateStore.appearance = resolvedAppearance
        let hour = AppStateStore.dayStartHour
        self.dayStartHour = hour
        self.textSize = AppStateStore.textSize
        self.lineSpacingPreset = AppStateStore.lineSpacing
        self.lastActiveLogicalDate = LogicalDay.logicalDate(from: Date(), startHour: hour)

        let pages = PageLibrary.scan(folderURL: store.folderURL, startHour: hour)
        self.pages = pages
        self.folderAccessible = (try? FileManager.default.contentsOfDirectory(atPath: store.folderURL.path)) != nil
        let today = LogicalDay.logicalDate(from: Date(), startHour: hour)
        if let latest = pages.filter({ $0.date == today }).max(by: { $0.modified < $1.modified }),
           let document = try? store.read(at: latest.url) {
            self.session = DocumentSession(document: document)
            session.load(document, restoreCursor: (document.content as NSString).length)
        } else {
            let url = PageLibrary.nextPageURL(in: store.folderURL, date: today)
            let draft = WritingDocument(fileURL: url, content: "", lastModified: Date())
            self.session = DocumentSession(document: draft)
            session.loadDraft(draft, date: today)
        }

        self.scriptContext = ScriptContext.detect(session.text, systemIsCJK: EditorConfiguration.isCJKSystemLanguage)
        self.autosave = AutosaveCoordinator(session: session, storeProvider: { store })
        autosave.dayStartHourProvider = { [weak self] in self?.dayStartHour ?? 4 }
        autosave.storeProvider = { [weak self] in self?.store ?? store }
        autosave.onSaved = { [weak self] _ in
            self?.saveErrorMessage = nil
            self?.refreshPages()
            self?.watchCurrentFile()
        }
        autosave.onSaveFailure = { [weak self] message in self?.saveErrorMessage = message }
        autosave.beforeSave = { [weak self] url, text in
            self?.preserveExternalEdit(at: url, localText: text)
        }
        startWatcher()
        watchCurrentFile()
        objectWillChange.sink { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                AppDelegate.installMenuCleanup()
            }
        }.store(in: &cancellables)
        if !folderAccessible && store.folderURL != WritingFolderStore.defaultURL {
            saveErrorMessage = String(localized: "Writing folder is missing or moved. Choose another in Settings.")
        }
    }

    private var cancellables: Set<AnyCancellable> = []

    /// Recomputed when typing pauses, so mixed pages adapt calmly
    /// instead of jittering on every keystroke.
    func updateScriptContext() {
        let detected = ScriptContext.detect(session.text, systemIsCJK: EditorConfiguration.isCJKSystemLanguage)
        if detected != scriptContext { scriptContext = detected }
    }

    // MARK: - Index

    func refreshPages() {
        folderAccessible = (try? FileManager.default.contentsOfDirectory(atPath: store.folderURL.path)) != nil
        pages = PageLibrary.scan(folderURL: store.folderURL, startHour: dayStartHour)
    }

    private func watchCurrentFile() {
        fileWatcher = FileWatcher(url: session.document.fileURL) { [weak self] in
            MainActor.assumeIsolated {
                self?.scheduleRefresh()
            }
        }
    }

    private func startWatcher() {
        watcher = FileWatcher(url: store.folderURL) { [weak self] in
            MainActor.assumeIsolated {
                self?.scheduleRefresh()
            }
        }
    }

    private func scheduleRefresh() {
        refreshWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.refreshPages()
            self?.checkExternalModification()
        }
        refreshWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    /// Preserve a genuine external edit as a conflict copy before local
    /// content overwrites it; mtime-only touches are ignored.
    private func preserveExternalEdit(at url: URL, localText: String) {
        guard !session.isDraft else { return }
        // A missing file is an external delete, not an edit: nothing to
        // preserve; the next save recreates it from the session.
        guard let diskText = try? String(contentsOf: url, encoding: .utf8) else { return }
        guard diskText != localText, diskText != session.lastSavedText else { return }
        let pageDate = LogicalDay.filenameParts(url.lastPathComponent)?.date ?? todayLogical
        let base = "\(pageDate)(conflict)"
        var conflictURL = store.folderURL.appendingPathComponent(base).appendingPathExtension("md")
        var index = 2
        while FileManager.default.fileExists(atPath: conflictURL.path) {
            conflictURL = store.folderURL
                .appendingPathComponent("\(base)-\(index)")
                .appendingPathExtension("md")
            index += 1
        }
        try? diskText.data(using: .utf8)?.write(to: conflictURL, options: .atomic)
        session.noteExternalBaseline(diskText)
        refreshPages()
    }

    private func checkExternalModification() {
        #if DEBUG
        CaretTextView.caretLog.append("check draft=\(session.isDraft) url=\(session.document.fileURL.lastPathComponent) exists=\(FileManager.default.fileExists(atPath: session.document.fileURL.path))")
        #endif
        guard !session.isDraft else { return }
        let url = session.document.fileURL
        guard let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
            .contentModificationDate
        else {
            // Vanished: an external rename/move within the folder keeps the
            // same inode; rebind instead of resurrecting the old name.
            #if DEBUG
            CaretTextView.caretLog.append("vanished identity=\(String(describing: session.fileIdentity)) match=\(String(describing: session.fileIdentity.flatMap { store.fileURL(matching: $0) }))")
            #endif
            if let identity = session.fileIdentity,
               let moved = store.fileURL(matching: identity) {
                session.rebind(to: moved)
                refreshPages()
                watchCurrentFile()
                return
            }
            openToday()
            return
        }
        #if DEBUG
        let fmModified = (try? FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate]) as? Date
        CaretTextView.caretLog.append("extcheck disk=\(modified.timeIntervalSince1970) fm=\(fmModified?.timeIntervalSince1970 ?? -1) doc=\(session.document.lastModified.timeIntervalSince1970) dirty=\(session.isDirty)")
        #endif
        let diskText = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        // mtime-only touches (sync services, atomic-write races) are not
        // external edits; compare content instead of timestamps.
        if diskText == session.text || diskText == session.lastSavedText { return }
        if session.isDirty {
            // Local wins; preserve the external version as a conflict copy,
            // once per genuine external change.
            let pageDate = LogicalDay.filenameParts(url.lastPathComponent)?.date ?? todayLogical
            let base = "\(pageDate)(conflict)"
            var conflictURL = store.folderURL.appendingPathComponent(base).appendingPathExtension("md")
            var index = 2
            while FileManager.default.fileExists(atPath: conflictURL.path) {
                conflictURL = store.folderURL
                    .appendingPathComponent("\(base)-\(index)")
                    .appendingPathExtension("md")
                index += 1
            }
            try? diskText.data(using: .utf8)?.write(to: conflictURL, options: .atomic)
            session.noteExternalBaseline(diskText)
            autosave.saveNow()
            refreshPages()
        } else {
            let cursor = session.cursorLocation
            let scroll = session.scrollY
            if let document = try? store.read(at: url) {
                session.load(
                    document,
                    restoreCursor: min(cursor, (document.content as NSString).length),
                    restoreScroll: scroll
                )
            }
        }
    }

    // MARK: - Pages

    func openPage(_ page: PageInfo) {
        leaveCurrentPage()
        guard let document = try? store.read(at: page.url) else { return }
        session.load(document, restoreCursor: (document.content as NSString).length)
        scriptContext = ScriptContext.detect(document.content, systemIsCJK: EditorConfiguration.isCJKSystemLanguage)
        refreshPages()
        watchCurrentFile()
    }

    func newDraft() {
        AppDelegate.ensureMainWindow()
        leaveCurrentPage()
        let url = PageLibrary.nextPageURL(in: store.folderURL, date: todayLogical)
        let draft = WritingDocument(fileURL: url, content: "", lastModified: Date())
        session.loadDraft(draft, date: todayLogical)
        scriptContext = ScriptContext.detect("", systemIsCJK: EditorConfiguration.isCJKSystemLanguage)
        refreshPages()
        watchCurrentFile()
    }

    func openToday() {
        refreshPages()
        if let latest = todayPages.max(by: { $0.modified < $1.modified }) {
            openPage(latest)
        } else {
            newDraft()
        }
    }

    /// Called before any page switch / quit: save, or clean up empty pages.
    func leaveCurrentPage() {
        closeFind(restoreFocus: false)
        if session.isDraft {
            // A draft with content must survive the switch even inside the
            // autosave debounce window; only truly empty drafts vanish.
            if !session.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                autosave.saveNow()
            }
            return
        }
        if session.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let url = session.document.fileURL
            // Never destroy disk content on a session/disk desync: if the
            // file still holds writing, restore it into the session instead.
            let disk = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
            guard disk.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                if let document = try? store.read(at: url) {
                    session.load(document, restoreCursor: (document.content as NSString).length)
                }
                return
            }
            NSWorkspace.shared.recycle([url]) { [weak self] _, _ in
                MainActor.assumeIsolated {
                    self?.refreshPages()
                }
            }
        } else {
            autosave.saveNow()
        }
    }

    func deletePage(_ page: PageInfo) {
        let isCurrent = page.url == session.document.fileURL && !session.isDraft
        NSWorkspace.shared.recycle([page.url]) { [weak self] trashed, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                var trashURL = trashed[page.url] ?? trashed.values.first
                if trashURL == nil {
                    // iCloud-managed folders can refuse the recycle/trashItem
                    // put-back path (NSCocoaError 513); a plain move still works.
                    trashURL = self.moveAsideToTrash(page.url)
                }
                guard let trashURL else {
                    let alert = NSAlert()
                    alert.messageText = "Couldn't Move to Trash"
                    alert.informativeText = "\(page.title.text.isEmpty ? page.url.lastPathComponent : page.title.text)\n\(error?.localizedDescription ?? "The file could not be moved to the Trash.")"
                    alert.runModal()
                    return
                }
                self.trashUndoStack.append((original: page.url, trash: trashURL, content: page.content))
                self.trashRedoStack.removeAll()
                if isCurrent { self.openToday() }
                self.refreshPages()
            }
        }
    }

    private func moveAsideToTrash(_ url: URL) -> URL? {
        let trashDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash", isDirectory: true)
        var dest = trashDir.appendingPathComponent(url.lastPathComponent)
        if FileManager.default.fileExists(atPath: dest.path) {
            let base = url.deletingPathExtension().lastPathComponent
            let ext = url.pathExtension
            let unique = "\(base)-\(UUID().uuidString.prefix(8))"
            dest = trashDir.appendingPathComponent(ext.isEmpty ? unique : "\(unique).\(ext)")
        }
        do {
            try FileManager.default.moveItem(at: url, to: dest)
            return dest
        } catch {
            return nil
        }
    }

    var trashUndoCount: Int { trashUndoStack.count }

    func isFavorite(_ page: PageInfo) -> Bool {
        favoritePageNames.contains(page.url.lastPathComponent)
    }

    // Favorites key on filename, not full path, so they survive folder moves.
    // Names of vanished files stay stored but render nothing until the file returns.
    func toggleFavorite(_ page: PageInfo) {
        let name = page.url.lastPathComponent
        if let index = favoritePageNames.firstIndex(of: name) {
            favoritePageNames.remove(at: index)
        } else {
            favoritePageNames.append(name)
        }
        AppStateStore.favoritePageNames = favoritePageNames
    }

    var currentTextView: NSTextView? {
        let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible })
        return (window?.firstResponder as? NSTextView) ?? Self.findTextView(in: window?.contentView)
    }

    func undoLast() {
        if let op = trashUndoStack.popLast() {
            restoreTrashed(op)
            trashRedoStack.append(op)
        } else {
            textUndoManager.undo()
        }
    }

    func redoLast() {
        if let op = trashRedoStack.popLast() {
            NSWorkspace.shared.recycle([op.original]) { [weak self] trashed, _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    let url = trashed[op.original] ?? trashed.values.first ?? op.trash
                    self.trashUndoStack.append((original: op.original, trash: url, content: op.content))
                    self.refreshPages()
                }
            }
        } else {
            textUndoManager.redo()
        }
    }

    private func restoreTrashed(_ op: (original: URL, trash: URL, content: String)) {
        // Never clobber a file that now occupies the original path.
        var destination = op.original
        if FileManager.default.fileExists(atPath: destination.path) {
            let base = op.original.deletingPathExtension().lastPathComponent + " (restored)"
            destination = op.original.deletingPathExtension().appendingPathExtension("md")
            destination = store.folderURL.appendingPathComponent(base).appendingPathExtension("md")
            var index = 2
            while FileManager.default.fileExists(atPath: destination.path) {
                destination = store.folderURL
                    .appendingPathComponent("\(base)-\(index)")
                    .appendingPathExtension("md")
                index += 1
            }
        }
        do {
            try FileManager.default.moveItem(at: op.trash, to: destination)
        } catch {
            // Trash may be TCC-protected; restore from the pre-delete snapshot.
            try? op.content.data(using: .utf8)?.write(to: destination, options: .atomic)
        }
        refreshPages()
    }

    // MARK: - Day rollover

    func noteKeystroke() {
        lastKeystroke = Date()
    }

    func reactivate() {
        refreshPages()
        let today = todayLogical
        if today != lastActiveLogicalDate {
            let typingRecently = lastKeystroke.map { Date().timeIntervalSince($0) < 30 } ?? false
            if !typingRecently {
                lastActiveLogicalDate = today
                openToday()
                return
            }
            // Never yank the page mid-thought; re-check on next activation.
            return
        }
        lastActiveLogicalDate = today
    }

    // MARK: - Overlays & search

    /// Opens the sidebar on the full history list (never a toggle).
    func openYourWriting() {
        AppDelegate.ensureMainWindow()
        refreshPages()
        searchQuery = ""
        searchRequested = false
        sidebarVisible = true
    }

    func toggleSidebar() {
        refreshPages()
        sidebarVisible.toggle()
        if !sidebarVisible {
            searchQuery = ""
            searchRequested = false
        }
    }

    func closeSidebar() {
        sidebarVisible = false
        searchQuery = ""
        searchRequested = false
    }

    func beginGlobalSearch() {
        AppDelegate.ensureMainWindow()
        sidebarVisible = true
        searchRequested = true
    }

    func clearSearch() {
        searchQuery = ""
        searchRequested = false
    }

    // MARK: - Appearance & settings

    static func systemAppearance() -> AppearanceMode {
        // NSApp.effectiveAppearance is not settled this early in launch.
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark" ? .dark : .light
    }

    func setAppearance(_ mode: AppearanceMode) {
        appearance = mode
        AppStateStore.appearance = mode
    }

    func setTextSize(_ size: Int) {
        textSize = size
        AppStateStore.textSize = size
    }

    func setLineSpacing(_ preset: LineSpacingPreset) {
        lineSpacingPreset = preset
        AppStateStore.lineSpacing = preset
    }

    func setDayStartHour(_ hour: Int) {
        dayStartHour = hour
        AppStateStore.dayStartHour = hour
        refreshPages()
    }

    func changeWritingFolder(to url: URL) {
        leaveCurrentPage()
        SandboxFolderAccess.switchAccess(to: url)
        store = DocumentStore(folderURL: url)
        AppStateStore.writingFolderPath = url.path
        watcher = nil
        fileWatcher = nil
        startWatcher()
        refreshPages()
        openToday()
    }

    // MARK: - Find

    @Published var findVisible = false
    @Published var findQuery = ""
    @Published var findMatches: [NSRange] = []
    @Published var findIndex = 0
    private var findSavedScroll: CGFloat?
    private var findSavedCaret: Int?

    var findCountLabel: String {
        if findMatches.isEmpty {
            return findQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "" : String(localized: "No matches")
        }
        return "\(findIndex + 1) / \(findMatches.count)"
    }

    func openFind() {
        AppDelegate.ensureMainWindow()
        if !findVisible {
            findSavedScroll = session.scrollY
            findSavedCaret = session.cursorLocation
            findVisible = true
        }
        refreshFindMatches(resetIndex: true)
        EditorCoordinator.current?.startFindFocusGuard()
        EditorCoordinator.current?.invalidateFindCursorRects()
        // SwiftUI focus alone is unreliable before the window is key; the
        // bridged NSTextField accepts AppKit firstResponder directly.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.focusFindField()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                self?.focusFindField()
            }
        }
    }

    private func focusFindField() {
        guard findVisible,
              let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible }),
              let field = Self.findTextField(in: window.contentView) else { return }
        // Re-asserting firstResponder on an already-editing field aborts its
        // field editor and swallows everything after the first character.
        if window.firstResponder === field || window.firstResponder === field.currentEditor() {
            return
        }
        window.makeFirstResponder(field)
        if let editor = field.currentEditor() as? NSTextView {
            let colors = EditorColors.resolve(for: appearance.colorScheme)
            editor.selectedTextAttributes = [.backgroundColor: colors.selection]
            editor.insertionPointColor = colors.text
        }
    }

    private static func findTextField(in view: NSView?) -> NSTextField? {
        guard let view else { return nil }
        if let field = view as? NSTextField { return field }
        for sub in view.subviews {
            if let found = findTextField(in: sub) { return found }
        }
        return nil
    }

    func closeFind(restoreFocus: Bool = true) {
        guard findVisible else { return }
        findVisible = false
        findQuery = ""
        findMatches = []
        findIndex = 0
        EditorCoordinator.current?.stopFindFocusGuard()
        EditorCoordinator.current?.clearFindHighlights()
        EditorCoordinator.current?.invalidateFindCursorRects()
        if let scroll = findSavedScroll {
            EditorCoordinator.current?.restoreScroll(scroll)
        }
        findSavedScroll = nil
        findSavedCaret = nil
        if restoreFocus {
            EditorCoordinator.current?.focusEditor()
        }
    }

    func findNext() {
        guard !findMatches.isEmpty else { return }
        findIndex = (findIndex + 1) % findMatches.count
        presentCurrentMatch()
    }

    func findPrevious() {
        guard !findMatches.isEmpty else { return }
        findIndex = (findIndex - 1 + findMatches.count) % findMatches.count
        presentCurrentMatch()
    }

    func refreshFindMatches(resetIndex: Bool = false) {
        guard findVisible else { return }
        defer { DispatchQueue.main.async { [weak self] in self?.focusFindField() } }
        findMatches = FindEngine.matchRanges(in: session.text, query: findQuery)
        if resetIndex {
            let caret = findSavedCaret ?? session.cursorLocation
            findIndex = findMatches.firstIndex(where: { $0.location >= caret }) ?? 0
        } else {
            findIndex = min(findIndex, max(0, findMatches.count - 1))
        }
        presentCurrentMatch(scroll: resetIndex)
    }

    private func presentCurrentMatch(scroll: Bool = true) {
        let current = findMatches.isEmpty ? nil : findMatches[findIndex]
        EditorCoordinator.current?.applyFindHighlights(
            matches: findMatches,
            current: current,
            colors: EditorColors.resolve(for: appearance.colorScheme)
        )
        if scroll, let current {
            EditorCoordinator.current?.scrollToRange(current)
        }
    }

    private static func findTextView(in view: NSView?) -> NSTextView? {
        guard let view else { return nil }
        if let textView = view as? NSTextView { return textView }
        for sub in view.subviews {
            if let found = findTextView(in: sub) { return found }
        }
        return nil
    }

    // MARK: - Lifecycle

    func forceSave() {
        autosave.saveNow()
    }
}