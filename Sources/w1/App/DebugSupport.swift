#if DEBUG
import AppKit

// Debug-only verification hooks (never compiled into release builds).
// Polls /tmp/w1-command.txt for: dump | insert | library | new | appearance <mode>
@MainActor
enum DebugSupport {
    private static let commandURL = URL(fileURLWithPath: "/tmp/w1-command.txt")
    private static var source: DispatchSourceTimer?
    private static var activity: NSObjectProtocol?
    private static var ticks = 0

    static func install() {
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .latencyCritical],
            reason: "debug verification polling"
        )
        let source = DispatchSource.makeTimerSource(queue: .global())
        source.schedule(deadline: .now(), repeating: 0.3)
        source.setEventHandler {
            ticks += 1
            try? "\(ticks) \(Date())".write(
                toFile: "/tmp/w1-heartbeat.txt", atomically: true, encoding: .utf8
            )
            guard let data = try? Data(contentsOf: commandURL),
                  let command = String(data: data, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines),
                  !command.isEmpty
            else { return }
            try? FileManager.default.removeItem(at: commandURL)
            DispatchQueue.main.async { execute(command) }
        }
        source.resume()
        self.source = source
    }

    private static func execute(_ command: String) {
        switch command {
        case "dump":
            dumpWindow()
        case "insert":
            insertSampleText()
        case "backspace":
            (NSApp.keyWindow?.firstResponder as? NSTextView)?.deleteBackward(nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { dumpWindow() }
        case "library":
            AppState.shared.toggleLibrary()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { dumpWindow() }
        case "new":
            AppState.shared.newDocument()
        case "fullscreen":
            NSApp.keyWindow?.toggleFullScreen(nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { dumpWindow() }
        case "scrollup":
            if let coordinator = NSApp.keyWindow?.firstResponder as? NSTextView,
               let scroll = coordinator.enclosingScrollView {
                let y = max(0, scroll.contentView.bounds.origin.y - 200)
                scroll.contentView.scroll(to: NSPoint(x: 0, y: y))
                scroll.reflectScrolledClipView(scroll.contentView)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { dumpWindow() }
        default:
            break
        }
    }

    private static func dumpWindow() {
        let state = """
        document: \(AppState.shared.session.document.fileURL.path)
        libraryVisible: \(AppState.shared.libraryVisible)
        cursor: \(AppState.shared.session.cursorLocation)
        textLength: \(AppState.shared.session.text.count)
        fullscreen: \(AppState.shared.isFullscreen)
        fadeSuppressed: \(AppState.shared.topFadeSuppressed)
        scrollY: \(AppState.shared.session.scrollY)
        trafficAlpha: \(NSApp.keyWindow?.standardWindowButton(.closeButton)?.alphaValue ?? -1)
        """
        try? state.write(toFile: "/tmp/w1-state.txt", atomically: true, encoding: .utf8)
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil }),
              let view = window.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)
        else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        if let data = rep.representation(using: .png, properties: [:]) {
            try? data.write(to: URL(fileURLWithPath: "/tmp/w1-debug.png"))
        }
    }

    private static func insertSampleText() {
        guard let textView = NSApp.keyWindow?.firstResponder as? NSTextView else { return }
        textView.insertText(
            "The Strange Comfort of Distance\nThere is something strange about looking at Earth from very far away.\n\n这是一段中文测试。Mixed 中英文 input should feel natural.",
            replacementRange: textView.selectedRange()
        )
    }
}
#endif