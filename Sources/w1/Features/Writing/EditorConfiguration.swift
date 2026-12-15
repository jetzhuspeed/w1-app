import AppKit
import SwiftUI

enum AppearanceMode: String, CaseIterable, Identifiable {
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var colorScheme: ColorScheme {
        switch self {
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct EditorColors {
    let background: NSColor
    let text: NSColor
    let insertionPoint: NSColor
    let selection: NSColor

    static func resolve(for scheme: ColorScheme) -> EditorColors {
        switch scheme {
        case .dark:
            return EditorColors(
                background: NSColor(srgbRed: 0x1C / 255, green: 0x1B / 255, blue: 0x19 / 255, alpha: 1),
                text: NSColor(srgbRed: 0xD8 / 255, green: 0xD2 / 255, blue: 0xC4 / 255, alpha: 1),
                insertionPoint: NSColor(srgbRed: 0xD8 / 255, green: 0xD2 / 255, blue: 0xC4 / 255, alpha: 1),
                selection: NSColor(srgbRed: 0x34 / 255, green: 0x31 / 255, blue: 0x2C / 255, alpha: 1)
            )
        default:
            return EditorColors(
                background: NSColor(srgbRed: 0xF5 / 255, green: 0xF0 / 255, blue: 0xE6 / 255, alpha: 1),
                text: NSColor(srgbRed: 0x3A / 255, green: 0x36 / 255, blue: 0x31 / 255, alpha: 1),
                insertionPoint: NSColor(srgbRed: 0x3A / 255, green: 0x36 / 255, blue: 0x31 / 255, alpha: 1),
                selection: NSColor(srgbRed: 0xE6 / 255, green: 0xDC / 255, blue: 0xC8 / 255, alpha: 1)
            )
        }
    }
}

enum ScriptContext {
    case cjk
    case latin

    /// Column: 32 hanzi vs ~62 latin characters at the body size.
    var columnWidth: CGFloat {
        switch self {
        case .cjk: return 32 * 19
        case .latin: return 590
        }
    }

    /// Paragraph gap: 0.9x the context line height (32.4 / 29.4).
    var paragraphSpacing: CGFloat {
        switch self {
        case .cjk: return 29.2
        case .latin: return 26.5
        }
    }

    var lineHeight: CGFloat {
        switch self {
        case .cjk: return 32.4
        case .latin: return 29.4
        }
    }

    static func detect(_ text: String, systemIsCJK: Bool) -> ScriptContext {
        var cjk = 0
        var latin = 0
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x4E00...0x9FFF, 0x3400...0x4DBF, 0x3000...0x303F, 0xFF00...0xFFEF:
                cjk += 1
            case 0x41...0x5A, 0x61...0x7A:
                latin += 1
            default:
                break
            }
        }
        if cjk + latin == 0 { return systemIsCJK ? .cjk : .latin }
        return cjk >= latin ? .cjk : .latin
    }
}

enum TextScript: String {
    case han, kana, hangul, latin, arabic, hebrew, thai, other
}

extension ScriptContext {
    static let languageKey = NSAttributedString.Key(rawValue: kCTLanguageAttributeName as String)

    static func script(of ch: UInt16) -> TextScript {
        switch ch {
        case 0x3040...0x30FF: return .kana
        case 0xAC00...0xD7AF, 0x1100...0x11FF, 0x3130...0x318F: return .hangul
        case 0x4E00...0x9FFF, 0x3400...0x4DBF: return .han
        case 0x0600...0x06FF, 0x0750...0x077F, 0xFB50...0xFDFF, 0xFE70...0xFEFF: return .arabic
        case 0x0590...0x05FF, 0xFB1D...0xFB4F: return .hebrew
        case 0x0E00...0x0E7F: return .thai
        case 0x41...0x5A, 0x61...0x7A, 0xC0...0x24F: return .latin
        default: return .other
        }
    }

    static func isRTL(_ text: String) -> Bool {
        for ch in text.utf16 {
            let script = script(of: ch)
            if script == .arabic || script == .hebrew { return true }
            if script != .other { return false }
        }
        return false
    }

    /// Document language from script evidence: kana implies Japanese,
    /// Hangul implies Korean, Han alone defaults to Chinese.
    static func documentLanguage(_ text: String) -> String {
        var hasKana = false, hasHangul = false, hasHan = false
        for ch in text.utf16 {
            switch script(of: ch) {
            case .kana: hasKana = true
            case .hangul: hasHangul = true
            case .han: hasHan = true
            default: break
            }
        }
        if hasKana { return "ja" }
        if hasHangul { return "ko" }
        if hasHan { return "zh-Hans" }
        return "en"
    }

    /// Per-run language tags so CoreText picks script-correct fonts
    /// (Japanese kanji must not land on Chinese Songti shapes).
    static func languageRuns(for text: String) -> [(range: NSRange, language: String)] {
        let ns = text as NSString
        let doc = documentLanguage(text)
        var runs: [(NSRange, String)] = []
        var index = 0
        while index < ns.length {
            let currentScript = script(of: ns.character(at: index))
            var end = index + 1
            while end < ns.length && script(of: ns.character(at: end)) == currentScript { end += 1 }
            var language: String
            switch currentScript {
            case .kana: language = "ja"
            case .hangul: language = "ko"
            case .han: language = doc == "ja" ? "ja" : (doc == "ko" ? "ko" : "zh-Hans")
            case .arabic: language = "ar"
            case .hebrew: language = "he"
            case .thai: language = "th"
            case .latin: language = "en"
            case .other: language = doc
            }
            if currentScript == .han {
                // In mixed documents, han belongs to the script it sits with:
                // next to kana it is Japanese, next to Hangul Korean.
                let before = index > 0 ? script(of: ns.character(at: index - 1)) : .other
                let after = end < ns.length ? script(of: ns.character(at: end)) : .other
                if before == .kana || after == .kana { language = "ja" }
                else if before == .hangul || after == .hangul { language = "ko" }
                else if doc == "zh-Hans" || doc == "en" { language = "zh-Hans" }
            }
            runs.append((NSRange(location: index, length: end - index), language))
            index = end
        }
        return runs
    }
}

struct EditorConfiguration {
    let fontSize: CGFloat = 19
    let minimumMargin: CGFloat = 48
    let topInset: CGFloat = 88
    let cursorWidth: CGFloat = 2
    // Natural line height + this spacing lands CJK at 1.7x and latin at
    // 1.55x simultaneously, because natural heights differ per script.
    let lineSpacing: CGFloat = 6.4
    let bottomWhitespaceFraction: CGFloat = 0.25
    let fullscreenCaretFraction: CGFloat = 0.40
    let fullscreenFadeHeight: CGFloat = 120

    var isCJKSystemLanguage: Bool {
        let preferred = Locale.preferredLanguages.first ?? "en"
        return preferred.hasPrefix("zh") || preferred.hasPrefix("ja") || preferred.hasPrefix("ko")
    }

    var font: NSFont {
        font(for: "zh-Hans")
    }

    /// Per-language cascade order: an explicit cascade list outranks language
    /// tags, so Japanese runs need a Japanese-first cascade or kanji land on
    /// Chinese Songti shapes (han unification).
    func font(for language: String) -> NSFont {
        let base = NSFont.systemFont(ofSize: fontSize)
        let descriptor = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
        let names: [String]
        switch language {
        case "ja": names = ["Hiragino Mincho ProN", "Songti SC", "AppleMyungjo"]
        case "ko": names = ["AppleMyungjo", "Songti SC", "Hiragino Mincho ProN"]
        default: names = ["Songti SC", "Songti TC", "Hiragino Mincho ProN", "AppleMyungjo"]
        }
        let cascade = names.map { NSFontDescriptor(fontAttributes: [.name: $0]) }
        let withFallback = descriptor.addingAttributes([.cascadeList: cascade])
        return NSFont(descriptor: withFallback, size: fontSize) ?? base
    }

    var caretHeight: CGFloat {
        font.ascender - font.descender
    }

    func paragraphStyle(for context: ScriptContext, quote: Bool = false) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        // Natural line height plus spacing keeps the caret glyph-sized;
        // fixed min/max line heights stretched it to the full line box.
        style.lineSpacing = lineSpacing
        style.paragraphSpacing = context.paragraphSpacing
        style.lineBreakStrategy = .pushOut
        if quote {
            style.alignment = .center
            style.paragraphSpacingBefore = context.lineHeight * 1.5
            style.paragraphSpacing = context.lineHeight * 1.5
        }
        return style
    }

    func typingAttributes(colors: EditorColors, context: ScriptContext) -> [NSAttributedString.Key: Any] {
        [
            .font: font,
            .foregroundColor: colors.text,
            .paragraphStyle: paragraphStyle(for: context)
        ]
    }
}