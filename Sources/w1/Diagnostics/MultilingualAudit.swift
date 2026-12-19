import AppKit
import CoreText

/// Mechanical multilingual audit: font fallback landing, tofu, line-start
/// kinsoku, normalization round-trip, search folding, paragraph direction.
/// Language-agnostic: checks mechanics, not meaning. Uses the same language
/// tagging and paragraph styles as the editor, so it audits real rendering.
enum MultilingualAudit {
    struct Finding {
        let language: String
        let kind: String
        let detail: String
    }

    static let corpus: [(lang: String, text: String)] = [
        ("en", "All human beings are born free and equal in dignity and rights. They are endowed with reason and conscience and should act towards one another in a spirit of brotherhood."),
        ("zh", "人人生而自由，在尊严和权利上一律平等。他们赋有理性和良心，并应以兄弟关系的精神相对待。"),
        ("ja", "すべての人間は、生まれながらにして自由であり、かつ、尊厳と権利とについて平等である。吾輩は猫である。名前はまだ無い。"),
        ("ko", "모든 인간은 태어날 때부터 자유로우며 그 존엄과 권리에 있어 동등하다. 죽는 날까지 하늘을 우러러 한 점 부끄럼이 없기를."),
        ("ar", "يولد جميع الناس أحرارًا متساوين في الكرامة والحقوق. وقد وهبوا عقلاً وضميرًا وعليهم أن يعامل بعضهم بعضًا بروح الإخاء."),
        ("he", "כל בני האדם נולדו בני חורין ושווים בערכם ובזכויותיהם. כולם חוננו בתבונה ובמצפון, לפיכך חובה עליהם לנהוג איש ברעהו ברוח של אחווה."),
        ("th", "มนุษย์ทั้งหลายเกิดมามีอิสระและเสมอภาคกันในศักดิ์ศรีและสิทธิ ต่างมีเหตุผลและมโนธรรม และควรปฏิบัติต่อกันด้วยจิตวิญญาณแห่งภราดรภาพ"),
        ("mixed", "机场的奇怪安慰 The Strange Comfort 吾輩は猫である 윤동주 서시 1984年")
    ]

    static func run() -> [Finding] {
        var findings: [Finding] = []
        let config = EditorConfiguration()
        for entry in corpus {
            findings.append(contentsOf: audit(text: entry.text, lang: entry.lang, config: config))
        }
        return findings
    }

    static func attributed(_ text: String, lang: String, config: EditorConfiguration) -> NSAttributedString {
        let context = ScriptContext.detect(text, systemIsCJK: lang == "zh" || lang == "ja" || lang == "ko")
        let ns = text as NSString
        let attr = NSMutableAttributedString(string: text, attributes: [
            .font: config.font,
            .paragraphStyle: config.paragraphStyle(for: context)
        ])
        ns.enumerateSubstrings(in: NSRange(location: 0, length: ns.length), options: .byParagraphs) { sub, range, _, _ in
            guard let sub else { return }
            if sub.hasPrefix("> ") {
                attr.addAttribute(.paragraphStyle, value: config.paragraphStyle(for: context, quote: true), range: range)
            } else if ScriptContext.isRTL(sub) {
                let rtl = NSMutableParagraphStyle()
                rtl.lineSpacing = config.lineSpacing
                rtl.paragraphSpacing = context.paragraphSpacing(config.fontSize, lineSpacing: config.lineSpacing)
                rtl.lineBreakStrategy = .pushOut
                rtl.alignment = .natural
                attr.addAttribute(.paragraphStyle, value: rtl, range: range)
            }
        }
        for run in ScriptContext.languageRuns(for: text) {
            attr.addAttribute(ScriptContext.languageKey, value: run.language, range: run.range)
            attr.addAttribute(.font, value: config.font(for: run.language), range: run.range)
        }
        return attr
    }

    static func audit(text: String, lang: String, config: EditorConfiguration) -> [Finding] {
        var findings: [Finding] = []
        let ns = text as NSString
        let attr = attributed(text, lang: lang, config: config)

        // 1. Font landing + tofu from real CoreText runs.
        let line = CTLineCreateWithAttributedString(attr)
        let runs = CTLineGetGlyphRuns(line) as NSArray
        for case let run as CTRun in runs {
            let attrs = CTRunGetAttributes(run) as NSDictionary
            guard let fontValue = attrs[kCTFontAttributeName as String] else { continue }
            let runFont = fontValue as! CTFont
            let range = CTRunGetStringRange(run)
            let substring = ns.substring(with: NSRange(location: range.location, length: range.length))
            let name = CTFontCopyPostScriptName(runFont) as String
            let script = ScriptContext.script(of: substring.utf16.first ?? 0)
            let runLang = (attrs[ScriptContext.languageKey.rawValue] as? String) ?? lang
            var glyphs = [CGGlyph](repeating: 0, count: substring.utf16.count)
            let chars = Array(substring.utf16)
            let ok = CTFontGetGlyphsForCharacters(runFont, chars, &glyphs, chars.count)
            if !ok || glyphs.contains(0) {
                findings.append(Finding(language: lang, kind: "tofu", detail: "no glyph in \(name) for \(substring)"))
            }
            if let expected = expectedFont(script: script, lang: runLang),
               !name.lowercased().contains(expected.lowercased()) {
                // Cascade fallback is legitimate when the preferred font
                // lacks the glyphs (e.g. simplified hanzi in a Japanese run).
                let preferred = preferredFontName(script: script, lang: runLang)
                var covers = true
                if let preferred {
                    let pf = CTFontCreateWithName(preferred as CFString, 19, nil)
                    var g = [CGGlyph](repeating: 0, count: chars.count)
                    covers = CTFontGetGlyphsForCharacters(pf, chars, &g, chars.count) && !g.contains(0)
                }
                if covers {
                    findings.append(Finding(language: lang, kind: "font-landing", detail: "\(script.rawValue) resolved to \(name), expected \(expected) (\(substring.prefix(12)))"))
                }
            }
        }

        // 2. Line-start kinsoku at the context column width.
        let context = ScriptContext.detect(text, systemIsCJK: lang == "zh" || lang == "ja" || lang == "ko")
        let typesetter = CTTypesetterCreateWithAttributedString(attr)
        var start = 0
        var lineIndex = 0
        while start < ns.length {
            let count = CTTypesetterSuggestLineBreak(typesetter, start, Double(context.columnWidth(config.fontSize)))
            guard count > 0 else { break }
            if lineIndex > 0 {
                let first = ns.character(at: start)
                if forbiddenLineStart(lang: lang).contains(first) {
                    findings.append(Finding(language: lang, kind: "kinsoku", detail: "line \(lineIndex + 1) starts with \(UnicodeScalar(first)!)"))
                }
            }
            start += count
            lineIndex += 1
        }

        // 3. Normalization round-trip through disk.
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("w1-audit-\(UUID().uuidString).md")
        do {
            try Data(text.utf8).write(to: tmp, options: .atomic)
            let back = try String(contentsOf: tmp, encoding: .utf8)
            if Array(back.unicodeScalars) != Array(text.unicodeScalars) {
                findings.append(Finding(language: lang, kind: "normalization", detail: "disk round-trip changed scalars"))
            }
            try? FileManager.default.removeItem(at: tmp)
        } catch {
            findings.append(Finding(language: lang, kind: "normalization", detail: "round-trip failed: \(error.localizedDescription)"))
        }

        // 4. Search folding across NFC/NFD (Korean jamo).
        let nfd = text.decomposedStringWithCanonicalMapping
        let needle = String(nfd.prefix(6))
        let foldedHay = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        let foldedNeedle = needle.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        if !foldedHay.contains(foldedNeedle) {
            findings.append(Finding(language: lang, kind: "search-folding", detail: "NFD query does not match NFC content under folding"))
        }

        // 5. Paragraph direction vs alignment.
        if ScriptContext.isRTL(text) {
            let alignment = (attr.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)?.alignment ?? .left
            if alignment != .natural && alignment != .right {
                findings.append(Finding(language: lang, kind: "rtl-alignment", detail: "RTL paragraph aligned \(alignment.rawValue) (expected natural/right)"))
            }
        }
        return findings
    }

    static func report(_ findings: [Finding]) -> String {
        var out = "# w.1 multilingual mechanical audit\n\n"
        if findings.isEmpty {
            out += "No mechanical findings.\n"
            return out
        }
        let grouped = Dictionary(grouping: findings, by: { $0.kind })
        for kind in grouped.keys.sorted() {
            out += "## \(kind)\n\n"
            for f in grouped[kind] ?? [] {
                out += "- [\(f.language)] \(f.detail)\n"
            }
            out += "\n"
        }
        return out
    }

    // MARK: - Helpers

    static func expectedFont(script: TextScript, lang: String) -> String? {
        switch script {
        case .kana: return "HiraMin"
        case .hangul: return "AppleMyungjo"
        case .han: return lang == "ja" ? "HiraMin" : "Songti"
        case .latin: return "NewYork"
        default: return nil
        }
    }

    static func preferredFontName(script: TextScript, lang: String) -> String? {
        switch script {
        case .kana: return "HiraMinProN-W3"
        case .han: return lang == "ja" ? "HiraMinProN-W3" : "STSongti-SC-Regular"
        case .hangul: return "AppleMyungjo"
        default: return nil
        }
    }

    static func forbiddenLineStart(lang: String) -> Set<UInt16> {
        var set = Set<UInt16>()
        for s in ",.!?)];:、。，．？！）］｝」』】〉〕…‥" { set.insert(s.utf16.first!) }
        if lang == "ja" {
            for s in "ーっゃゅょゎぁぃぅぇぉゕゖ" { set.insert(s.utf16.first!) }
        }
        if lang == "ar" || lang == "he" {
            for s in "،؛؟" { set.insert(s.utf16.first!) }
        }
        return set
    }
}