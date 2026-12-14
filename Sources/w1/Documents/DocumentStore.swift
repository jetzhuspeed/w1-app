import Foundation

final class DocumentStore {
    let folderURL: URL
    private let fileManager = FileManager.default

    init(folderURL: URL) {
        self.folderURL = folderURL
        try? fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)
    }

    func createDocument(named base: String) throws -> WritingDocument {
        let url = Self.uniqueURL(for: base, in: folderURL)
        try write("", to: url)
        return WritingDocument(fileURL: url, content: "", lastModified: Date())
    }

    func read(at url: URL) throws -> WritingDocument {
        let content = try String(contentsOf: url, encoding: .utf8)
        let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
            .contentModificationDate ?? Date()
        return WritingDocument(fileURL: url, content: content, lastModified: modified)
    }

    func write(_ text: String, to url: URL) throws {
        try Data(text.utf8).write(to: url, options: .atomic)
    }

    static func uniqueURL(for base: String, in folder: URL, excluding: URL? = nil) -> URL {
        let fm = FileManager.default
        var candidate = folder.appendingPathComponent(base).appendingPathExtension("md")
        var index = 2
        while fm.fileExists(atPath: candidate.path), candidate != excluding {
            candidate = folder
                .appendingPathComponent("\(base) \(index)")
                .appendingPathExtension("md")
            index += 1
        }
        return candidate
    }
}