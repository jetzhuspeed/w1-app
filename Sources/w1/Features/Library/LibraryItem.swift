import Foundation

struct LibraryItem: Identifiable, Equatable {
    var id: URL { fileURL }
    let fileURL: URL
    let title: String
    let lastModified: Date
}

struct LibraryGroup: Identifiable {
    let id: String
    let label: String
    let items: [LibraryItem]
}