import AppKit
import Foundation

/// Sandboxed (Mac App Store) builds may only write outside their container
/// after the user grants a folder via NSOpenPanel; a security-scoped bookmark
/// keeps that grant alive across launches. Direct builds bypass all of this.
@MainActor
enum SandboxFolderAccess {
    static var isSandboxed: Bool {
        ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil
    }

    private(set) static var launchFolder: URL?
    private static var accessedURL: URL?

    static func prepareAtLaunch() {
        guard isSandboxed else { return }
        launchFolder = obtainAccess()
    }

    static func switchAccess(to url: URL) {
        guard isSandboxed else { return }
        stopAccess()
        if isInsideContainer(url) {
            AppStateStore.writingFolderBookmark = nil
        } else {
            saveBookmark(for: url)
            startAccess(url)
        }
    }

    private static func obtainAccess() -> URL {
        if let url = bookmarkedURL(), isAccessible(url) {
            AppStateStore.writingFolderPath = url.path
            return url
        }
        stopAccess()
        if let path = AppStateStore.writingFolderPath {
            let url = URL(fileURLWithPath: path, isDirectory: true)
            if isInsideContainer(url) { return url }
        }
        if let url = promptForFolder() {
            AppStateStore.writingFolderPath = url.path
            saveBookmark(for: url)
            startAccess(url)
            return url
        }
        let fallback = WritingFolderStore.defaultURL
        try? FileManager.default.createDirectory(at: fallback, withIntermediateDirectories: true)
        AppStateStore.writingFolderPath = fallback.path
        AppStateStore.writingFolderBookmark = nil
        return fallback
    }

    private static func bookmarkedURL() -> URL? {
        guard let data = AppStateStore.writingFolderBookmark else { return nil }
        var stale = false
        guard let url = try? URL(
            resolvingBookmarkData: data,
            options: [.withSecurityScope],
            relativeTo: nil,
            bookmarkDataIsStale: &stale
        ) else { return nil }
        startAccess(url)
        if stale, let fresh = try? url.bookmarkData(
            options: [.withSecurityScope],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) {
            AppStateStore.writingFolderBookmark = fresh
        }
        return url
    }

    private static func promptForFolder() -> URL? {
        // W1App.init runs before SwiftUI creates NSApp; force the singleton.
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        app.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = NSLocalizedString("Choose", comment: "")
        panel.message = NSLocalizedString("Choose the folder where w.1 keeps your writing.", comment: "")
        panel.directoryURL = suggestedDirectory()
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return url
    }

    private static func suggestedDirectory() -> URL {
        if let path = AppStateStore.writingFolderPath {
            return URL(fileURLWithPath: path, isDirectory: true).deletingLastPathComponent()
        }
        return realHome.appendingPathComponent("Documents", isDirectory: true)
    }

    /// NSHomeDirectory() points at the container under sandbox; the panel
    /// should still open on the user's real Documents on first launch.
    private static var realHome: URL {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: dir), isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    private static func isAccessible(_ url: URL) -> Bool {
        (try? FileManager.default.contentsOfDirectory(atPath: url.path)) != nil
    }

    private static func isInsideContainer(_ url: URL) -> Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        return path == home || path.hasPrefix(home + "/")
    }

    private static func saveBookmark(for url: URL) {
        if let data = try? url.bookmarkData(
            options: [.withSecurityScope],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) {
            AppStateStore.writingFolderBookmark = data
        }
    }

    private static func startAccess(_ url: URL) {
        stopAccess()
        if url.startAccessingSecurityScopedResource() {
            accessedURL = url
        }
    }

    private static func stopAccess() {
        accessedURL?.stopAccessingSecurityScopedResource()
        accessedURL = nil
    }
}