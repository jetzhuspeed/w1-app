import AppKit
import Combine
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published var appearance: AppearanceMode
    @Published var libraryVisible = false
    @Published var saveErrorMessage: String?
    @Published var isFullscreen = false
    @Published var topFadeSuppressed = false

    let configuration = EditorConfiguration()
    let session: DocumentSession
    let autosave: AutosaveCoordinator
    let library = LibraryViewModel()
    private(set) var store: DocumentStore

    private init() {
        let store = DocumentStore(folderURL: WritingFolderStore.resolve())
        self.store = store
        let resolvedAppearance = AppStateStore.appearance ?? Self.systemAppearance()
        self.appearance = resolvedAppearance
        AppStateStore.appearance = resolvedAppearance

        var document: WritingDocument?
        var restoreCursor: Int?
        var restoreScroll: CGFloat?
        if let path = AppStateStore.lastDocumentPath,
           FileManager.default.fileExists(atPath: path),
           let loaded = try? store.read(at: URL(fileURLWithPath: path)) {
            document = loaded
            if Calendar.current.isDateInToday(loaded.lastModified) {
                restoreCursor = (loaded.content as NSString).length
            } else {
                restoreCursor = AppStateStore.cursorLocation
                restoreScroll = CGFloat(AppStateStore.scrollY)
            }
        }
        if document == nil {
            document = try? store.createDocument()
        }
        let resolved = document ?? WritingDocument(
            fileURL: store.folderURL.appendingPathComponent("Untitled.md"),
            content: "",
            lastModified: Date()
        )
        self.session = DocumentSession(document: resolved)
        if restoreCursor != nil || restoreScroll != nil {
            session.load(resolved, restoreCursor: restoreCursor, restoreScroll: restoreScroll)
        }

        self.autosave = AutosaveCoordinator(session: session, storeProvider: { store })
        autosave.storeProvider = { [weak self] in self?.store ?? store }
        autosave.onSaved = { [weak self] _ in self?.persistState() }
        autosave.onSaveFailure = { [weak self] message in self?.saveErrorMessage = message }
        persistState()
    }

    // MARK: - Documents

    func newDocument() {
        autosave.saveNow()
        do {
            let document = try store.createDocument()
            session.load(document)
            persistState()
            if libraryVisible { library.refresh(store: store) }
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }

    func openDocument(at url: URL) {
        guard url != session.document.fileURL else {
            closeLibrary()
            return
        }
        autosave.saveNow()
        do {
            let document = try store.read(at: url)
            session.load(document)
            persistState()
            closeLibrary()
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }

    // MARK: - Library

    func toggleLibrary() {
        libraryVisible.toggle()
        if libraryVisible { library.refresh(store: store) }
    }

    func closeLibrary() {
        libraryVisible = false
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
        autosave.saveNow()
        store = DocumentStore(folderURL: url)
        AppStateStore.writingFolderPath = url.path

        let documents = store.listDocuments()
        if let first = documents.first, let loaded = try? store.read(at: first.fileURL) {
            session.load(loaded)
        } else if let created = try? store.createDocument() {
            session.load(created)
        }
        persistState()
        if libraryVisible { library.refresh(store: store) }
    }

    // MARK: - Lifecycle

    func forceSaveAndPersist() {
        autosave.saveNow()
        persistState()
    }

    func persistState() {
        AppStateStore.lastDocumentPath = session.document.fileURL.path
        AppStateStore.cursorLocation = session.cursorLocation
        AppStateStore.scrollY = Double(session.scrollY)
    }
}