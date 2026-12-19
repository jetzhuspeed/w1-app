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
    private var failureCount = 0
    var dayStartHourProvider: () -> Int = { 4 }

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
                failureCount += 1
                let delay = min(30.0, pow(2.0, Double(failureCount)))
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                    self?.saveNow()
                }
                return false
            }
        }

        var url = session.document.fileURL
        if !FileManager.default.fileExists(atPath: url.path) {
            if let identity = session.fileIdentity,
               let moved = store.fileURL(matching: identity) {
                // External rename/move: follow the inode, keep the new name.
                session.rebind(to: moved)
                url = moved
            } else {
                // External delete: preserve under a fresh page name instead
                // of resurrecting the vanished one.
                let date = LogicalDay.filenameParts(url.lastPathComponent)?.date
                    ?? LogicalDay.logicalDate(from: Date(), startHour: dayStartHourProvider())
                url = PageLibrary.nextPageURL(in: store.folderURL, date: date)
            }
        }
        beforeSave?(url, session.text)
        do {
            try store.write(session.text, to: url)
            session.markSaved(as: savedDocument(at: url, store: store))
            failureCount = 0
            onSaved?(url)
            return true
        } catch {
            onSaveFailure?(error.localizedDescription)
            failureCount += 1
            let delay = min(30.0, pow(2.0, Double(failureCount)))
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.saveNow()
            }
            return false
        }
    }

    private func savedDocument(at url: URL, store: DocumentStore) -> WritingDocument {
        let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
            .contentModificationDate ?? Date()
        return WritingDocument(fileURL: url, content: session.text, lastModified: modified)
    }
}