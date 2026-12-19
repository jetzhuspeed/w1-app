import Foundation

enum LogicalDay {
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
        guard let date = Calendar.current.date(from: comps) else { return nil }
        return dateString(from: date) == string ? date : nil
    }

    /// A day begins at `startHour` (default 04:00), so late-night writing
    /// stays on the previous logical day.
    static func logicalDate(from date: Date, startHour: Int) -> String {
        dateString(from: date.addingTimeInterval(-Double(startHour) * 3600))
    }

    static func filenameParts(_ name: String) -> (date: String, sequence: Int)? {
        let base = (name as NSString).deletingPathExtension
        guard let date = date(from: String(base.prefix(10))) != nil ? String(base.prefix(10)) : nil else {
            return nil
        }
        let rest = base.dropFirst(10)
        if rest.isEmpty { return (date, 1) }
        guard rest.hasPrefix("-"), let seq = Int(rest.dropFirst()), seq >= 2 else { return nil }
        return (date, seq)
    }
}

struct PageInfo: Identifiable, Equatable {
    var id: URL { url }
    let url: URL
    let date: String
    let sequence: Int
    let created: Date
    let modified: Date
    let title: DerivedTitle
    let preview: String
    let content: String

    var isEmpty: Bool {
        content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

enum PageLibrary {
    static func scan(folderURL: URL, startHour: Int) -> [PageInfo] {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: [.creationDateKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        let pages: [PageInfo] = urls
            .filter { $0.pathExtension.lowercased() == "md" }
            .compactMap { url in
                let values = try? url.resourceValues(forKeys: [.creationDateKey, .contentModificationDateKey])
                let created = values?.creationDate ?? Date()
                let modified = values?.contentModificationDate ?? created
                let content = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
                let parts = LogicalDay.filenameParts(url.lastPathComponent)
                return PageInfo(
                    url: url,
                    date: parts?.date ?? LogicalDay.logicalDate(from: created, startHour: startHour),
                    sequence: parts?.sequence ?? 0,
                    created: created,
                    modified: modified,
                    title: DocumentTitleResolver.derive(from: content),
                    preview: DocumentTitleResolver.preview(from: content),
                    content: content
                )
            }
        return pages.sorted {
            if $0.date != $1.date { return $0.date > $1.date }
            if $0.sequence != $1.sequence { return $0.sequence > $1.sequence }
            return $0.created > $1.created
        }
    }

    static func nextPageURL(in folderURL: URL, date: String) -> URL {
        let fm = FileManager.default
        let names = (try? fm.contentsOfDirectory(atPath: folderURL.path)) ?? []
        var maxSequence = 0
        for name in names {
            if let parts = LogicalDay.filenameParts(name), parts.date == date {
                maxSequence = max(maxSequence, parts.sequence)
            }
        }
        let base = maxSequence == 0 ? date : "\(date)-\(maxSequence + 1)"
        return folderURL.appendingPathComponent(base).appendingPathExtension("md")
    }

    static func groupTitle(for date: String) -> String {
        guard let day = LogicalDay.date(from: date) else { return date }
        return day.formatted(.dateTime.month(.abbreviated).day().weekday(.abbreviated).locale(AppLanguage.locale))
    }
}