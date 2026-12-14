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
                background: NSColor(srgbRed: 0.086, green: 0.086, blue: 0.090, alpha: 1),
                text: NSColor(srgbRed: 0.910, green: 0.902, blue: 0.882, alpha: 1),
                insertionPoint: NSColor(srgbRed: 0.816, green: 0.808, blue: 0.788, alpha: 1),
                selection: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.16)
            )
        default:
            return EditorColors(
                background: NSColor(srgbRed: 0.980, green: 0.969, blue: 0.949, alpha: 1),
                text: NSColor(srgbRed: 0.169, green: 0.165, blue: 0.157, alpha: 1),
                insertionPoint: NSColor(srgbRed: 0.25, green: 0.245, blue: 0.235, alpha: 1),
                selection: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.10)
            )
        }
    }
}

struct EditorConfiguration {
    var fontSize: CGFloat = 18
    var lineHeightMultiple: CGFloat = 1.6
    var paragraphSpacing: CGFloat = 10
    var writingWidth: CGFloat = 680
    var minimumMargin: CGFloat = 40
    var topInset: CGFloat = 96

    var font: NSFont {
        let base = NSFont.systemFont(ofSize: fontSize)
        let descriptor = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
        return NSFont(descriptor: descriptor, size: fontSize) ?? base
    }

    var paragraphStyle: NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineHeightMultiple = lineHeightMultiple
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