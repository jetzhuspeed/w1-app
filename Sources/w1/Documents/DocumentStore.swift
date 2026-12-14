import Foundation

final class DocumentStore {
    let folderURL: URL
    private let fileManager = FileManager.default

    init(folderURL: URL) {
        self.folderURL = folderURL
        try? fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)
    }

    func listDocuments() -> [WritingDocument] {
        guard let urls = try? fileManager.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        return urls
            .filter { $0.pathExtension.lowercased() == "md" }
            .compactMap { url -> WritingDocument? in
                let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
                    .contentModificationDate ?? .distantPast
                let content = readPreview(of: url)
                return WritingDocument(fileURL: url, content: content, lastModified: modified)
            }
            .sorted { $0.lastModified > $1.lastModified }
    }

    func createDocument() throws -> WritingDocument {
        try createDocument(named: DocumentTitleResolver.untitled)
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

    func rename(_ url: URL, toTitle title: String) throws -> URL {
        let base = DocumentTitleResolver.sanitizedFilename(from: title)
        if url.deletingPathExtension().lastPathComponent == base { return url }
        let target = Self.uniqueURL(for: base, in: folderURL, excluding: url)
        try fileManager.moveItem(at: url, to: target)
        return target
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

    private func readPreview(of url: URL) -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return "" }
        defer { try? handle.close() }
        let data = handle.readData(ofLength: 2048)
        return String(data: data, encoding: .utf8) ?? ""
    }
}