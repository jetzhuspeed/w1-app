import Foundation

enum AppStateStore {
    private static let defaults = UserDefaults.standard

    private enum Key {
        static let appearance = "appearance"
        static let writingFolderPath = "writingFolderPath"
        static let dayStartHour = "dayStartHour"
    }

    static var appearance: AppearanceMode? {
        get { AppearanceMode(rawValue: defaults.string(forKey: Key.appearance) ?? "") }
        set { defaults.set(newValue?.rawValue, forKey: Key.appearance) }
    }

    static var writingFolderPath: String? {
        get { defaults.string(forKey: Key.writingFolderPath) }
        set { defaults.set(newValue, forKey: Key.writingFolderPath) }
    }

    static var dayStartHour: Int {
        get {
            let value = defaults.object(forKey: Key.dayStartHour) as? Int
            return value ?? 4
        }
        set { defaults.set(newValue, forKey: Key.dayStartHour) }
    }
}