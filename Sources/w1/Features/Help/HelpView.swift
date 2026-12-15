import SwiftUI

struct HelpView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme

    private var colors: EditorColors { EditorColors.resolve(for: colorScheme) }

    private var blocks: [HelpBlock] {
        let lang = Bundle.main.preferredLocalizations.first ?? "en"
        let url = Bundle.main.url(forResource: "HELP", withExtension: "md", subdirectory: "\(lang).lproj")
            ?? Bundle.main.url(forResource: "HELP", withExtension: "md")
        let text = (url.flatMap { try? String(contentsOf: $0, encoding: .utf8) }) ?? ""
        return HelpParser.parse(text)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(blocks) { block in
                    view(for: block)
                }
            }
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 48)
            .padding(.vertical, 56)
        }
        .background(Color(nsColor: colors.background))
        .preferredColorScheme(appState.appearance.colorScheme)
    }

    @ViewBuilder
    private func view(for block: HelpBlock) -> some View {
        switch block {
        case .h1(let text):
            inline(text)
                .font(.system(size: 28, weight: .regular, design: .serif))
                .foregroundStyle(Color(nsColor: colors.text))
                .padding(.bottom, 4)
        case .h2(let text):
            inline(text)
                .font(.system(size: 19, weight: .semibold, design: .serif))
                .foregroundStyle(Color(nsColor: colors.text))
                .padding(.top, 14)
        case .p(let text):
            inline(text)
                .font(.system(size: 15, design: .serif))
                .lineSpacing(5)
                .foregroundStyle(Color(nsColor: colors.text).opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
        case .bullet(let text):
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("·")
                    .foregroundStyle(Color(nsColor: colors.text).opacity(0.5))
                inline(text)
                    .font(.system(size: 15, design: .serif))
                    .lineSpacing(5)
                    .foregroundStyle(Color(nsColor: colors.text).opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .table(let rows):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    HStack(alignment: .firstTextBaseline, spacing: 16) {
                        inline(row.0)
                            .font(.system(size: 13, weight: index == 0 ? .semibold : .regular, design: .serif))
                            .frame(width: 150, alignment: .leading)
                        inline(row.1)
                            .font(.system(size: 13, weight: index == 0 ? .semibold : .regular, design: .serif))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .foregroundStyle(Color(nsColor: colors.text).opacity(index == 0 ? 0.6 : 0.92))
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func inline(_ text: String) -> Text {
        let attributed = (try? AttributedString(
            markdown: text,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(text)
        return Text(attributed)
    }
}

enum HelpBlock: Identifiable {
    case h1(String)
    case h2(String)
    case p(String)
    case bullet(String)
    case table([(String, String)])

    var id: String {
        switch self {
        case .h1(let t): return "h1\(t)"
        case .h2(let t): return "h2\(t)"
        case .p(let t): return "p\(t)"
        case .bullet(let t): return "b\(t)"
        case .table(let r): return "t\(r.count)\(r.first?.0 ?? "")"
        }
    }
}

enum HelpParser {
    static func parse(_ text: String) -> [HelpBlock] {
        var blocks: [HelpBlock] = []
        var paragraph: [String] = []
        var table: [(String, String)] = []

        func flushParagraph() {
            guard !paragraph.isEmpty else { return }
            blocks.append(.p(paragraph.joined(separator: " ")))
            paragraph = []
        }
        func flushTable() {
            guard !table.isEmpty else { return }
            blocks.append(.table(table))
            table = []
        }

        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("|") {
                flushParagraph()
                let cells = line.split(separator: "|").map {
                    $0.trimmingCharacters(in: .whitespaces)
                }
                if cells.count >= 2, !cells[0].allSatisfy({ $0 == "-" || $0 == " " }) {
                    table.append((cells[0], cells[1]))
                }
                continue
            }
            flushTable()
            if line.isEmpty {
                flushParagraph()
            } else if line.hasPrefix("## ") {
                flushParagraph()
                blocks.append(.h2(String(line.dropFirst(3))))
            } else if line.hasPrefix("# ") {
                flushParagraph()
                blocks.append(.h1(String(line.dropFirst(2))))
            } else if line.hasPrefix("- ") {
                flushParagraph()
                blocks.append(.bullet(String(line.dropFirst(2))))
            } else {
                paragraph.append(line)
            }
        }
        flushParagraph()
        flushTable()
        return blocks
    }
}