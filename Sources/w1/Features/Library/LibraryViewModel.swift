import Foundation
import Combine

@MainActor
final class LibraryViewModel: ObservableObject {
    @Published private(set) var groups: [LibraryGroup] = []

    func refresh(store: DocumentStore) {
        Task.detached { [weak self] in
            let items = store.listDocuments().map {
                LibraryItem(fileURL: $0.fileURL, title: $0.displayTitle, lastModified: $0.lastModified)
            }
            let groups = Self.group(items)
            await MainActor.run {
                self?.groups = groups
            }
        }
    }

    nonisolated static func group(_ items: [LibraryItem]) -> [LibraryGroup] {
        let calendar = Calendar.current
        var order: [String] = []
        var buckets: [String: [LibraryItem]] = [:]

        for item in items {
            let label: String
            if calendar.isDateInToday(item.lastModified) {
                label = "Today"
            } else if calendar.isDateInYesterday(item.lastModified) {
                label = "Yesterday"
            } else {
                label = item.lastModified.formatted(.dateTime.month(.abbreviated).day())
            }
            if buckets[label] == nil {
                order.append(label)
                buckets[label] = []
            }
            buckets[label]?.append(item)
        }

        return order.map { LibraryGroup(id: $0, label: $0, items: buckets[$0] ?? []) }
    }
}