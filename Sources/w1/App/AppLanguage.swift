import AppKit

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case en
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case ja
    case ko
    case de
    case fr
    case es
    case pt
    case it
    case nl
    case ru
    case ar

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return String(localized: "System Default")
        case .en: return "English"
        case .zhHans: return "简体中文"
        case .zhHant: return "繁體中文"
        case .ja: return "日本語"
        case .ko: return "한국어"
        case .de: return "Deutsch"
        case .fr: return "Français"
        case .es: return "Español"
        case .pt: return "Português"
        case .it: return "Italiano"
        case .nl: return "Nederlands"
        case .ru: return "Русский"
        case .ar: return "العربية"
        }
    }

    static var stored: AppLanguage {
        guard let raw = UserDefaults.standard.stringArray(forKey: "AppleLanguages")?.first,
              let language = AppLanguage(rawValue: raw) else { return .system }
        return language
    }

    static var running: AppLanguage {
        AppLanguage(rawValue: Bundle.main.preferredLocalizations.first ?? "en") ?? .en
    }

    static var systemPreferred: AppLanguage {
        let pref = Locale.preferredLanguages.first ?? "en"
        if pref.hasPrefix("zh") {
            let traditional = pref.contains("Hant") || pref.contains("TW")
                || pref.contains("HK") || pref.contains("MO")
            return traditional ? .zhHant : .zhHans
        }
        switch String(pref.prefix(2)) {
        case "ja": return .ja
        case "ko": return .ko
        case "de": return .de
        case "fr": return .fr
        case "es": return .es
        case "pt": return .pt
        case "it": return .it
        case "nl": return .nl
        case "ru": return .ru
        case "ar": return .ar
        default: return .en
        }
    }

    static var effective: AppLanguage {
        stored == .system ? systemPreferred : stored
    }

    static var needsRestart: Bool { effective != running }

    static var locale: Locale {
        effective == .system ? Locale.current : Locale(identifier: effective.rawValue)
    }

    func apply() {
        if self == .system {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.set([rawValue], forKey: "AppleLanguages")
        }
    }
}

enum AppRelauncher {
    static func restart() {
        // A detached shell outlives terminate; an in-process timer would not.
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "sleep 0.7; /usr/bin/open -n \"$1\"", "--", Bundle.main.bundleURL.path]
        try? task.run()
        NSApp.terminate(nil)
    }
}