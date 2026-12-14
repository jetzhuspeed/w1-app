import Foundation

struct PageRecord: Codable, Equatable {
    var date: String
    var marked: Bool = false
    var cursor: Int = 0
    var scroll: Double = 0
}

final class PageMetadataStore {
    private(set) var records: [String: PageRecord] = [:]
    let fileURL: URL

    init(folderURL: URL) {
        self.fileURL = folderURL.appendingPathComponent("page-metadata.json")
        load()
    }

    func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([String: PageRecord].self, from: data)
        else { return }
        records = decoded
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        guard let data = try? encoder.encode(records) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func record(for name: String) -> PageRecord? {
        records[name]
    }

    func ensure(_ name: String, record: PageRecord) {
        if records[name] == nil { records[name] = record }
    }

    func update(_ name: String, _ mutate: (inout PageRecord) -> Void) {
        var record = records[name] ?? PageRecord(date: "")
        mutate(&record)
        records[name] = record
        save()
    }

    static func dateString(from date: Date) -> String {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    static func date(from string: String) -> Date? {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        return Calendar.current.date(from: comps)
    }

    static func filenameDate(_ name: String) -> String? {
        let base = (name as NSString).deletingPathExtension
        guard base.count >= 10 else { return nil }
        let prefix = String(base.prefix(10))
        guard let parsed = date(from: prefix), dateString(from: parsed) == prefix else { return nil }
        let rest = base.dropFirst(10)
        guard rest.isEmpty || rest.hasPrefix(" ") || rest.hasPrefix("-") else { return nil }
        return prefix
    }
}