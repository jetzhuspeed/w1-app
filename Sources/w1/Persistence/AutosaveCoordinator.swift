import Foundation

@MainActor
final class AutosaveCoordinator {
    private let session: DocumentSession
    var storeProvider: () -> DocumentStore

    var onSaved: ((URL) -> Void)?
    var onSaveFailure: ((String) -> Void)?

    let debounceInterval: TimeInterval = 0.5
    let maxDirtyInterval: TimeInterval = 5.0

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
        var url = session.document.fileURL
        do {
            try store.write(session.text, to: url)
            if session.isAutoNamed {
                let title = DocumentTitleResolver.title(from: session.text)
                if title != DocumentTitleResolver.untitled {
                    let renamed = try store.rename(url, toTitle: title)
                    if renamed != url {
                        url = renamed
                        session.isAutoNamed = false
                    }
                }
            }
            session.markSaved(as: WritingDocument(
                fileURL: url,
                content: session.text,
                lastModified: Date()
            ))
            onSaved?(url)
            return true
        } catch {
            onSaveFailure?(error.localizedDescription)
            return false
        }
    }
}