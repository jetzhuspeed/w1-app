import Foundation

struct WritingDocument: Identifiable, Equatable {
    var id: URL { fileURL }
    let fileURL: URL
    let content: String
    let lastModified: Date
}