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
    let findMatchBackground: NSColor
    let findMatchText: NSColor

    static func resolve(for scheme: ColorScheme) -> EditorColors {
        switch scheme {
        case .dark:
            return EditorColors(
                background: NSColor(srgbRed: 0x1C / 255, green: 0x1B / 255, blue: 0x19 / 255, alpha: 1),
                text: NSColor(srgbRed: 0xD8 / 255, green: 0xD2 / 255, blue: 0xC4 / 255, alpha: 1),
                insertionPoint: NSColor(srgbRed: 0xD8 / 255, green: 0xD2 / 255, blue: 0xC4 / 255, alpha: 1),
                selection: NSColor(srgbRed: 0x34 / 255, green: 0x31 / 255, blue: 0x2C / 255, alpha: 1),
                findMatchBackground: NSColor(srgbRed: 0x8A / 255, green: 0x73 / 255, blue: 0x48 / 255, alpha: 1),
                findMatchText: NSColor(srgbRed: 0xFF / 255, green: 0xF7 / 255, blue: 0xE6 / 255, alpha: 1)
            )
        default:
            return EditorColors(
                background: NSColor(srgbRed: 0xF5 / 255, green: 0xF0 / 255, blue: 0xE6 / 255, alpha: 1),
                text: NSColor(srgbRed: 0x3A / 255, green: 0x36 / 255, blue: 0x31 / 255, alpha: 1),
                insertionPoint: NSColor(srgbRed: 0x3A / 255, green: 0x36 / 255, blue: 0x31 / 255, alpha: 1),
                selection: NSColor(srgbRed: 0xE6 / 255, green: 0xDC / 255, blue: 0xC8 / 255, alpha: 1),
                findMatchBackground: NSColor(srgbRed: 0xE7 / 255, green: 0xD3 / 255, blue: 0xA3 / 255, alpha: 1),
                findMatchText: NSColor(srgbRed: 0x2B / 255, green: 0x27 / 255, blue: 0x22 / 255, alpha: 1)
            )
        }
    }
}

enum LineSpacingPreset: String, CaseIterable, Identifiable {
    case compact
    case `default`
    case relaxed

    var id: String { rawValue }

    var label: String {
        switch self {
        case .compact: return "Compact"
        case .default: return "Default"
        case .relaxed: return "Relaxed"
        }
    }

    var factor: CGFloat {
        switch self {
        case .compact: return 0.7
        case .default: return 1.0
        case .relaxed: return 1.4
        }
    }
}

enum ScriptContext {
    case cjk
    case latin

    /// Column keeps character counts at any body size: 32 hanzi / ~62 latin.
    func columnWidth(_ fontSize: CGFloat) -> CGFloat {
        switch self {
        case .cjk: return 32 * fontSize
        case .latin: return 590 * fontSize / 19
        }
    }

    func naturalLineHeight(_ fontSize: CGFloat) -> CGFloat {
        switch self {
        case .cjk: return fontSize * 26 / 19
        case .latin: return fontSize * 23 / 19
        }
    }

    func lineHeight(_ fontSize: CGFloat, lineSpacing: CGFloat) -> CGFloat {
        naturalLineHeight(fontSize) + lineSpacing
    }

    /// Paragraph gap: 0.9x the context line height.
    func paragraphSpacing(_ fontSize: CGFloat, lineSpacing: CGFloat) -> CGFloat {
        0.9 * lineHeight(fontSize, lineSpacing: lineSpacing)
    }

    /// Punctuation aid context is the paragraph being typed, not the whole
    /// document: an English sentence inside a CJK page keeps ASCII points.
    /// Empty paragraphs inherit the nearest non-empty preceding paragraph.
    /// A soft break (U+2028) starts a fresh input line: it neither carries
    /// the CJK line above into the new line's context nor inherits into an
    /// empty one, so English typed after Shift+Return keeps ASCII points.
    static func wantsFullwidthPunctuation(in text: NSString, at location: Int) -> Bool {
        let separators = CharacterSet(charactersIn: "\n\u{2028}")
        var end = location
        while true {
            let found = text.rangeOfCharacter(from: separators, options: .backwards, range: NSRange(location: 0, length: end))
            let start = found.location == NSNotFound ? 0 : found.location + 1
            if end > start {
                return containsCJK(text, NSRange(location: start, length: end - start))
            }
            if found.location != NSNotFound, text.character(at: found.location) == 0x2028 {
                return false
            }
            guard start > 0 else { return false }
            end = start - 1
        }
    }

    private static func containsCJK(_ text: NSString, _ range: NSRange) -> Bool {
        guard range.length > 0 else { return false }
        for i in range.location..<NSMaxRange(range) {
            switch text.character(at: i) {
            case 0x4E00...0x9FFF, 0x3400...0x4DBF, 0x3040...0x30FF,
                 0xAC00...0xD7AF, 0x1100...0x11FF, 0x3130...0x318F,
                 0x3000...0x303F, 0xFF00...0xFFEF:
                return true
            default:
                break
            }
        }
        return false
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
        var runStart = 0
        var currentLang: String?
        var index = 0
        while index < ns.length {
            let ch = ns.character(at: index)
            let sc = script(of: ch)
            var language: String
            switch sc {
            case .kana: language = "ja"
            case .hangul: language = "ko"
            case .han:
                // In mixed documents, han belongs to the script it sits with.
                let before = index > 0 ? script(of: ns.character(at: index - 1)) : .other
                let after = index + 1 < ns.length ? script(of: ns.character(at: index + 1)) : .other
                if before == .kana || after == .kana { language = "ja" }
                else if before == .hangul || after == .hangul { language = "ko" }
                else { language = doc == "ja" ? "ja" : (doc == "ko" ? "ko" : "zh-Hans") }
            case .arabic: language = "ar"
            case .hebrew: language = "he"
            case .thai: language = "th"
            case .latin: language = "en"
            case .other:
                // Punctuation/spaces/digits stay in the neighboring run so
                // CoreText pair kerning (hanzi + punctuation) is not broken
                // by run boundaries.
                language = currentLang ?? doc
            }
            if let cur = currentLang, cur != language {
                runs.append((NSRange(location: runStart, length: index - runStart), cur))
                runStart = index
            }
            currentLang = language
            index += 1
        }
        if let cur = currentLang {
            runs.append((NSRange(location: runStart, length: ns.length - runStart), cur))
        }
        return runs
    }
}

struct EditorConfiguration {
    static func columnWidth(in width: CGFloat, context: ScriptContext, fontSize: CGFloat) -> CGFloat {
        min(context.columnWidth(fontSize), max(280, width - 96))
    }


    let fontSize: CGFloat
    let spacingFactor: CGFloat
    let minimumMargin: CGFloat = 48
    /// Click slack beyond the text column so a full line's end is clickable.
    let caretOverflow: CGFloat = 4
    let topInset: CGFloat = 88
    let cursorWidth: CGFloat = 2

    init(fontSize: CGFloat = 19, spacingFactor: CGFloat = 1) {
        self.fontSize = fontSize
        self.spacingFactor = spacingFactor
    }

    // Natural line height + this spacing lands CJK at 1.7x and latin at
    // 1.55x at the default size; presets scale the spacing, not the ratios'
    // intent, and everything derived scales with the body size.
    var lineSpacing: CGFloat {
        fontSize * (6.4 / 19) * spacingFactor
    }
    let bottomWhitespaceFraction: CGFloat = 0.25
    let fullscreenCaretFraction: CGFloat = 0.40
    let fullscreenFadeHeight: CGFloat = 120

    static var isCJKSystemLanguage: Bool {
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
        // New York (system serif) carries CJK punctuation at 1.5em advance,
        // which reads as an extra space after every comma/period. CJK runs
        // must therefore use a CJK base font (1em punctuation); the cascade
        // only covers scripts the base lacks.
        let baseName: String?
        let names: [String]
        switch language {
        case "ja":
            baseName = "HiraMinProN-W3"
            names = ["Songti SC", "AppleMyungjo"]
        case "ko":
            baseName = "AppleMyungjo"
            names = ["Songti SC", "Hiragino Mincho ProN"]
        case "zh-Hans", "zh-Hant", "zh":
            baseName = language == "zh-Hant" ? "Songti TC" : "Songti SC"
            names = ["Hiragino Mincho ProN", "AppleMyungjo"]
        default:
            baseName = nil
            names = ["Songti SC", "Songti TC", "Hiragino Mincho ProN", "AppleMyungjo"]
        }
        let base: NSFont
        if let baseName, let named = NSFont(name: baseName, size: fontSize) {
            base = named
        } else {
            let system = NSFont.systemFont(ofSize: fontSize)
            base = NSFont(descriptor: system.fontDescriptor.withDesign(.serif) ?? system.fontDescriptor, size: fontSize) ?? system
        }
        let cascade = names.map { NSFontDescriptor(fontAttributes: [.name: $0]) }
        let withFallback = base.fontDescriptor.addingAttributes([.cascadeList: cascade])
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
        style.paragraphSpacing = context.paragraphSpacing(fontSize, lineSpacing: lineSpacing)
        style.lineBreakStrategy = .pushOut
        if quote {
            style.alignment = .center
            style.paragraphSpacingBefore = context.lineHeight(fontSize, lineSpacing: lineSpacing) * 1.5
            style.paragraphSpacing = context.lineHeight(fontSize, lineSpacing: lineSpacing) * 1.5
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
extension NSImage {
    func tinted(with color: NSColor) -> NSImage {
        let image = self.copy() as? NSImage ?? self
        image.lockFocus()
        color.set()
        NSRect(origin: .zero, size: image.size).fill(using: .sourceAtop)
        image.unlockFocus()
        image.isTemplate = false
        return image
    }
}
