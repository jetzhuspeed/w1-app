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
        let base = NSFont.systemFont(ofSize: fontSize)
        let descriptor = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
        let cascade = [
            "Songti SC", "Songti TC", "Hiragino Mincho ProN", "AppleMyungjo"
        ].map { NSFontDescriptor(fontAttributes: [.name: $0]) }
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