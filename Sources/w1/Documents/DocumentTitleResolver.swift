import Foundation

struct DerivedTitle: Equatable {
    var text: String
    var isFormal: Bool
}

enum DocumentTitleResolver {
    static func derive(from content: String) -> DerivedTitle {
        guard let line = firstMeaningfulLine(content) else {
            return DerivedTitle(text: "", isFormal: false)
        }
        let formal = line.hasPrefix("# ")
        return DerivedTitle(text: clean(line), isFormal: formal)
    }

    static func preview(from content: String) -> String {
        let lines = content.split(separator: "\n", omittingEmptySubsequences: false)
        var seenTitle = false
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            if !seenTitle {
                seenTitle = true
                continue
            }
            return clean(trimmed)
        }
        return ""
    }

    static func firstMeaningfulLine(_ content: String) -> String? {
        for line in content.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        return nil
    }

    static func clean(_ line: String) -> String {
        var s = line
        let leading: [String] = [
            #"^[-*+]\s+\[[ xX]\]\s+"#,
            #"^#{1,6}\s+"#,
            #"^>\s?"#,
            #"^([-*+]|\d+[.)])\s+"#
        ]
        for pattern in leading {
            if let range = s.range(of: pattern, options: .regularExpression) {
                s.removeSubrange(range)
            }
        }
        if let range = s.range(of: #"\[([^\]]*)\]\([^)]*\)"#, options: .regularExpression) {
            let inner = s[range]
            if let open = inner.firstIndex(of: "["), let close = inner.firstIndex(of: "]") {
                s.replaceSubrange(range, with: inner[inner.index(after: open)..<close])
            }
        }
        for marker in ["**", "__", "~~", "`", "*", "_"] {
            s = s.replacingOccurrences(of: marker, with: "")
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func sanitizedFilename(from title: String) -> String {
        let invalid = CharacterSet(charactersIn: "/:\\?%*|\"<>")
            .union(.controlCharacters)
            .union(.newlines)
        let cleaned = title
            .components(separatedBy: invalid)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespaces)
        if cleaned.isEmpty || cleaned == "." || cleaned == ".." {
            return "page"
        }
        return String(cleaned.prefix(80))
    }
}