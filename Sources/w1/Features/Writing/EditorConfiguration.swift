import AppKit
import SwiftUI

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "Follow System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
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

struct EditorConfiguration {
    let fontSize: CGFloat = 19
    let writingWidth: CGFloat = 620
    let minimumMargin: CGFloat = 48
    let topInset: CGFloat = 72
    let cursorWidth: CGFloat = 2
    let fullscreenCaretFraction: CGFloat = 0.40
    let fullscreenFadeHeight: CGFloat = 120

    var isCJKSystemLanguage: Bool {
        let preferred = Locale.preferredLanguages.first ?? "en"
        return preferred.hasPrefix("zh") || preferred.hasPrefix("ja") || preferred.hasPrefix("ko")
    }

    var lineHeight: CGFloat { isCJKSystemLanguage ? 33 : 28 }
    var paragraphSpacing: CGFloat { isCJKSystemLanguage ? 16 : 14 }

    var font: NSFont {
        let base = NSFont.systemFont(ofSize: fontSize)
        let descriptor = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
        let cascade = [
            "Songti SC", "Songti TC", "Hiragino Mincho ProN", "AppleMyungjo"
        ].map { NSFontDescriptor(fontAttributes: [.name: $0]) }
        let withFallback = descriptor.addingAttributes([.cascadeList: cascade])
        return NSFont(descriptor: withFallback, size: fontSize) ?? base
    }

    var paragraphStyle: NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        // Fixed line height keeps mixed CJK/Latin lines on an even grid.
        style.minimumLineHeight = lineHeight
        style.maximumLineHeight = lineHeight
        style.paragraphSpacing = paragraphSpacing
        return style
    }

    func typingAttributes(colors: EditorColors) -> [NSAttributedString.Key: Any] {
        [
            .font: font,
            .foregroundColor: colors.text,
            .paragraphStyle: paragraphStyle
        ]
    }
}