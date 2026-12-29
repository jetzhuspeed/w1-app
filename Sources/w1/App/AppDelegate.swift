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
        if let about = menu.items.firstIndex(where: { $0.title == NSLocalizedString("About w.1", comment: "") }),
           about + 2 < menu.items.count,
           menu.items[about + 1].isSeparatorItem,
           menu.items[about + 2].keyEquivalent == "," {
            menu.removeItem(at: about + 1)
        }
        for item in menu.items where item.action == NSSelectorFromString("toggleSidebar:") {
            menu.removeItem(item)
        }
        for item in menu.items where item.action == #selector(NSWindow.toggleFullScreen(_:)) {
            item.keyEquivalent = "f"
            item.keyEquivalentModifierMask = [.control, .command]
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let menuCleanup = MenuCleanupDelegate()

    /// Single instance: a second launch activates the existing one instead
    /// of opening a competing autosave writer on the same folder. Runs before
    /// the sandbox folder prompt so a duplicate launch never shows a panel.
    static func exitIfAnotherInstanceRunning() {
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
            .filter { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
        if let existing = others.first {
            existing.activate(options: [.activateAllWindows])
            exit(0)
        }
    }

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
                AppState.shared.forceSave()
            }
        }
        center.addObserver(
            forName: NSWindow.willCloseNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                AppState.shared.forceSave()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated {
            AppState.shared.leaveCurrentPage()
        }
    }

    static func installMenuCleanup() {
        let submenus = [NSApp.mainMenu?.items.first?.submenu, NSApp.helpMenu]
        for submenu in submenus {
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
                && $0.identifier?.rawValue != "help"
                && $0.title != NSLocalizedString("w.1 Help", comment: "")
                && !($0.identifier?.rawValue.contains("Settings") ?? false)
                && !$0.title.contains("Settings") && !$0.title.contains("设置")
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