import Foundation

enum AppStateStore {
    private static let defaults = UserDefaults.standard

    private enum Key {
        static let writingFolderPath = "writingFolderPath"
        static let lastDocumentPath = "lastDocumentPath"
        static let cursorLocation = "cursorLocation"
        static let scrollY = "scrollY"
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