import Foundation

enum AppStateStore {
    private static let defaults = UserDefaults.standard

    private enum Key {
        static let appearance = "appearance"
        static let writingFolderPath = "writingFolderPath"
        static let writingFolderBookmark = "writingFolderBookmark"
        static let dayStartHour = "dayStartHour"
        static let textSize = "textSize"
        static let lineSpacing = "lineSpacing"
        static let favoritePageNames = "favoritePageNames"
    }

    static var appearance: AppearanceMode? {
        get { AppearanceMode(rawValue: defaults.string(forKey: Key.appearance) ?? "") }
        set { defaults.set(newValue?.rawValue, forKey: Key.appearance) }
    }

    static var writingFolderPath: String? {
        get { defaults.string(forKey: Key.writingFolderPath) }
        set { defaults.set(newValue, forKey: Key.writingFolderPath) }
    }

    static var writingFolderBookmark: Data? {
        get { defaults.data(forKey: Key.writingFolderBookmark) }
        set { defaults.set(newValue, forKey: Key.writingFolderBookmark) }
    }

    static var textSize: Int {
        get {
            let value = defaults.object(forKey: Key.textSize) as? Int
            return value ?? 19
        }
        set { defaults.set(newValue, forKey: Key.textSize) }
    }

    static var lineSpacing: LineSpacingPreset {
        get { LineSpacingPreset(rawValue: defaults.string(forKey: Key.lineSpacing) ?? "") ?? .default }
        set { defaults.set(newValue.rawValue, forKey: Key.lineSpacing) }
    }

    static var dayStartHour: Int {
        get {
            let value = defaults.object(forKey: Key.dayStartHour) as? Int
            return value ?? 4
        }
        set { defaults.set(newValue, forKey: Key.dayStartHour) }
    }

    static var favoritePageNames: [String] {
        get { defaults.stringArray(forKey: Key.favoritePageNames) ?? [] }
        set { defaults.set(newValue, forKey: Key.favoritePageNames) }
    }
}