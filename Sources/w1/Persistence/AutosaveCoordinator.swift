import Foundation

@MainActor
final class AutosaveCoordinator {
    private let session: DocumentSession
    var storeProvider: () -> DocumentStore

    var onSaved: ((URL) -> Void)?
    /// Runs before any write so external edits are preserved even when a
    /// safety save would otherwise overwrite them first.
    var beforeSave: ((URL, String) -> Void)?
    var onSaveFailure: ((String) -> Void)?

    let debounceInterval: TimeInterval = 1.0
    let maxDirtyInterval: TimeInterval = 1.0

    private var debounceWorkItem: DispatchWorkItem?
    private var safetyWorkItem: DispatchWorkItem?

    init(session: DocumentSession, storeProvider: @escaping () -> DocumentStore) {
        self.session = session
        self.storeProvider = storeProvider
    }

    func textDidChange() {
        debounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.saveNow()
        }
        debounceWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + debounceInterval, execute: work)

        if safetyWorkItem == nil {
            let safety = DispatchWorkItem { [weak self] in
                self?.saveNow()
            }
            safetyWorkItem = safety
            DispatchQueue.main.asyncAfter(deadline: .now() + maxDirtyInterval, execute: safety)
        }
    }

    @discardableResult
    func saveNow() -> Bool {
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        safetyWorkItem?.cancel()
        safetyWorkItem = nil

        guard session.isDirty else { return true }

        let store = storeProvider()
        if session.isDraft {
            guard !session.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return true
            }
            let url = PageLibrary.nextPageURL(in: store.folderURL, date: session.draftDate)
            do {
                try store.write(session.text, to: url)
                session.markSaved(as: savedDocument(at: url, store: store))
                onSaved?(url)
                return true
            } catch {
                onSaveFailure?(error.localizedDescription)
                textDidChange()
                return false
            }
        }

        let url = session.document.fileURL
        beforeSave?(url, session.text)
        do {
            try store.write(session.text, to: url)
            session.markSaved(as: savedDocument(at: url, store: store))
            onSaved?(url)
            return true
        } catch {
            onSaveFailure?(error.localizedDescription)
            textDidChange()
            return false
        }
    }

    private func savedDocument(at url: URL, store: DocumentStore) -> WritingDocument {
        let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
            .contentModificationDate ?? Date()
        return WritingDocument(fileURL: url, content: session.text, lastModified: modified)
    }
}