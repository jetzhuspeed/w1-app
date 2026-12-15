import AppKit

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case en
    case zhHans = "zh-Hans"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return String(localized: "System Default")
        case .en: return "English"
        case .zhHans: return "简体中文"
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
        (Locale.preferredLanguages.first ?? "en").hasPrefix("zh") ? .zhHans : .en
    }

    static var effective: AppLanguage {
        stored == .system ? systemPreferred : stored
    }

    static var needsRestart: Bool { effective != running }

    static var locale: Locale {
        switch effective {
        case .system: return Locale.current
        case .en: return Locale(identifier: "en")
        case .zhHans: return Locale(identifier: "zh-Hans")
        }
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