import AppKit

final class MenuCleanupDelegate: NSObject, NSMenuDelegate {
    weak var original: NSMenuDelegate?

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if let original, original.responds(to: aSelector) { return original }
        return nil
    }

    override func responds(to aSelector: Selector!) -> Bool {
        super.responds(to: aSelector) || (original?.responds(to: aSelector) ?? false)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        original?.menuNeedsUpdate?(menu)
        Self.clean(menu)
    }

    func menuWillOpen(_ menu: NSMenu) {
        original?.menuWillOpen?(menu)
        Self.clean(menu)
    }

    static func clean(_ menu: NSMenu) {
        if let first = menu.items.first, first.isSeparatorItem {
            menu.removeItem(first)
        }
        if let about = menu.items.firstIndex(where: { $0.title == "About w.1" }),
           about + 2 < menu.items.count,
           menu.items[about + 1].isSeparatorItem,
           menu.items[about + 2].title.hasPrefix("Settings") {
            menu.removeItem(at: about + 1)
        }
        for item in menu.items where item.title == "Toggle Sidebar" {
            menu.removeItem(item)
        }
        for item in menu.items where item.title == "Enter Full Screen" || item.title == "Exit Full Screen" {
            item.keyEquivalent = "f"
            item.keyEquivalentModifierMask = [.control, .command]
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let menuCleanup = MenuCleanupDelegate()
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSWindow.allowsAutomaticWindowTabbing = false
        NSApp.activate(ignoringOtherApps: true)
        Self.installMenuCleanup()

        Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in
            MainActor.assumeIsolated {
                Self.installMenuCleanup()
            }
        }
        NotificationCenter.default.addObserver(
            forName: NSMenu.didBeginTrackingNotification,
            object: nil,
            queue: .main
        ) { note in
            MainActor.assumeIsolated {
                if let menu = note.object as? NSMenu {
                    MenuCleanupDelegate.clean(menu)
                }
            }
        }

        #if DEBUG
        DebugSupport.install()
        #endif

        let center = NotificationCenter.default
        center.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                AppState.shared.reactivate()
                Self.installMenuCleanup()
            }
        }
        center.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                AppState.shared.leaveCurrentPage()
            }
        }
        center.addObserver(
            forName: NSWindow.willCloseNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                AppState.shared.leaveCurrentPage()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated {
            AppState.shared.leaveCurrentPage()
        }
    }

    static func installMenuCleanup() {
        for title in [nil, "Help"] as [String?] {
            let submenu = title == nil
                ? NSApp.mainMenu?.items.first?.submenu
                : NSApp.mainMenu?.items.first(where: { $0.title == title })?.submenu
            guard let submenu else { continue }
            if submenu.delegate !== Self.menuCleanup {
                Self.menuCleanup.original = submenu.delegate
                submenu.delegate = Self.menuCleanup
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            Self.ensureMainWindow()
        }
        return true
    }

    static var openWindowAction: ((String) -> Void)?

    /// SwiftUI WindowGroup does not recreate a window on Dock reopen.
    static func ensureMainWindow() {
        let hasMain = NSApp.windows.contains {
            $0.isVisible && $0.styleMask.contains(.titled) && $0.frame.height > 200
                && $0.title != "w.1 Help" && !$0.title.contains("Settings")
        }
        if !hasMain {
            if let openWindowAction {
                openWindowAction("main")
            } else {
                NSApp.sendAction(#selector(NSResponder.newWindowForTab(_:)), to: nil, from: nil)
            }
        }
    }
}