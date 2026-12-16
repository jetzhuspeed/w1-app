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
    }

    func load(_ document: WritingDocument, restoreCursor: Int? = nil, restoreScroll: CGFloat? = nil) {
        self.loadID = UUID()
        self.document = document
        self.text = document.content
        self.lastSavedText = document.content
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