import Foundation

enum WritingFolderStore {
    static var defaultURL: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("w.1", isDirectory: true)
    }

    static func resolve() -> URL {
        if let path = AppStateStore.writingFolderPath {
            return URL(fileURLWithPath: path, isDirectory: true)
        }
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("w.1", isDirectory: true)
    }
}