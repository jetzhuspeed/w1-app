import Foundation

/// Pure match computation for the in-page find bar. Folding mirrors the
/// library search so behaviour stays consistent across the app.
enum FindEngine {
    static func matchRanges(in text: String, query: String) -> [NSRange] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        var ranges: [NSRange] = []
        var searchStart = text.startIndex
        while searchStart < text.endIndex,
              let found = text.range(
                  of: trimmed,
                  options: [.caseInsensitive, .diacriticInsensitive],
                  range: searchStart..<text.endIndex
              ) {
            ranges.append(NSRange(found, in: text))
            searchStart = found.upperBound
        }
        return ranges
    }
}