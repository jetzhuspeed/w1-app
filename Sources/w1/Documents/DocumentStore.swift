import Foundation

final class DocumentStore {
    let folderURL: URL
    private let fileManager = FileManager.default

    init(folderURL: URL, createIfMissing: Bool = true) {
        self.folderURL = folderURL
        // Never resurrect a stale custom folder that was moved or deleted;
        // only the default folder is auto-created on first run.
        if createIfMissing {
            try? fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)
        }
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

    func fileURL(matching identity: (dev: UInt64, ino: UInt64)) -> URL? {
        guard let urls = try? fileManager.contentsOfDirectory(at: folderURL, includingPropertiesForKeys: nil) else { return nil }
        for url in urls where url.pathExtension.lowercased() == "md" {
            if let ident = DocumentSession.identity(of: url), ident == identity { return url }
        }
        return nil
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