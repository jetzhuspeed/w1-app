import Foundation
import Combine

@MainActor
final class DocumentSession: ObservableObject {
    @Published private(set) var document: WritingDocument
    @Published private(set) var text: String
    private(set) var isDirty = false
    /// Last content known to be on disk; lets the watcher ignore mtime-only
    /// touches (sync services) instead of spawning conflict copies.
    private(set) var lastSavedText = ""
    private(set) var fileIdentity: (dev: UInt64, ino: UInt64)?
    var isDraft = false
    var draftDate = ""

    var cursorLocation: Int = 0
    var scrollY: CGFloat = 0

    private(set) var restoreCursor: Int?
    private(set) var restoreScroll: CGFloat?
    private(set) var loadID = UUID()

    init(document: WritingDocument) {
        self.document = document
        self.text = document.content
        self.lastSavedText = document.content
        self.fileIdentity = Self.identity(of: document.fileURL)
    }

    nonisolated static func identity(of url: URL) -> (dev: UInt64, ino: UInt64)? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let dev = attrs[.systemNumber] as? UInt64,
              let ino = attrs[.systemFileNumber] as? UInt64 else { return nil }
        return (dev, ino)
    }

    /// Rebind to a moved/renamed file without touching text or dirty state.
    func rebind(to url: URL) {
        document = WritingDocument(fileURL: url, content: text, lastModified: document.lastModified)
        fileIdentity = Self.identity(of: url)
    }

    func load(_ document: WritingDocument, restoreCursor: Int? = nil, restoreScroll: CGFloat? = nil) {
        self.loadID = UUID()
        self.document = document
        self.text = document.content
        self.lastSavedText = document.content
        self.fileIdentity = Self.identity(of: document.fileURL)
        self.isDirty = false
        self.isDraft = false
        self.cursorLocation = restoreCursor ?? 0
        self.scrollY = restoreScroll ?? 0
        self.restoreCursor = restoreCursor
        self.restoreScroll = restoreScroll
    }

    func loadDraft(_ document: WritingDocument, date: String) {
        load(document, restoreCursor: 0)
        isDraft = true
        draftDate = date
    }

    func updateText(_ newText: String) {
        guard newText != text else { return }
        text = newText
        isDirty = true
    }

    func markSaved(as document: WritingDocument) {
        self.document = document
        lastSavedText = document.content
        fileIdentity = Self.identity(of: document.fileURL)
        isDirty = false
        isDraft = false
    }

    func noteExternalBaseline(_ text: String) {
        lastSavedText = text
    }

    func consumeRestoreState() {
        restoreCursor = nil
        restoreScroll = nil
    }
}