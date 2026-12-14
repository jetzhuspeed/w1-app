import Foundation

enum AppStateStore {
    private static let defaults = UserDefaults.standard

    private enum Key {
        static let appearance = "appearance"
        static let writingFolderPath = "writingFolderPath"
        static let lastDocumentPath = "lastDocumentPath"
        static let cursorLocation = "cursorLocation"
        static let scrollY = "scrollY"
    }

    static var appearance: AppearanceMode {
        get { AppearanceMode(rawValue: defaults.string(forKey: Key.appearance) ?? "") ?? .system }
        set { defaults.set(newValue.rawValue, forKey: Key.appearance) }
    }

    static var writingFolderPath: String? {
        get { defaults.string(forKey: Key.writingFolderPath) }
        set { defaults.set(newValue, forKey: Key.writingFolderPath) }
    }

    static var lastDocumentPath: String? {
        get { defaults.string(forKey: Key.lastDocumentPath) }
        set { defaults.set(newValue, forKey: Key.lastDocumentPath) }
    }

    static var cursorLocation: Int {
        get { defaults.integer(forKey: Key.cursorLocation) }
        set { defaults.set(newValue, forKey: Key.cursorLocation) }
    }

    static var scrollY: Double {
        get { defaults.double(forKey: Key.scrollY) }
        set { defaults.set(newValue, forKey: Key.scrollY) }
    }
}