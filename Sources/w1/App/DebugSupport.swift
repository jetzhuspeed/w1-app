#if DEBUG
import AppKit

// Debug-only verification hooks (never compiled into release builds).
// Polls /tmp/w1-command.txt for:
// dump | insert | backspace | library | new | fullscreen | scrollup | probe | hittest
@MainActor
enum DebugSupport {
    private static let commandURL: URL = {
        if let suffix = ProcessInfo.processInfo.environment["W1_CMD_SUFFIX"] {
            return URL(fileURLWithPath: "/tmp/w1-command-\(suffix).txt")
        }
        return URL(fileURLWithPath: "/tmp/w1-command.txt")
    }()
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
        case "insertfile":
            if let tv = editorTextView(), let text = try? String(contentsOfFile: "/tmp/w1-insert.txt", encoding: .utf8) {
                tv.insertText(text, replacementRange: tv.selectedRange())
            }
        case "backspace":
            (NSApp.keyWindow?.firstResponder as? NSTextView)?.deleteBackward(nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { dumpWindow() }
        case "library":
            AppState.shared.toggleSidebar()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { dumpWindow() }
        case "new":
            AppState.shared.newDraft()
        case "fullscreen":
            NSApp.keyWindow?.toggleFullScreen(nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { dumpWindow() }
        case "scrolltop":
            if let textView = findTextView(in: NSApp.windows.first(where: { $0.isVisible })?.contentView),
               let scroll = textView.enclosingScrollView {
                scroll.contentView.scroll(to: .zero)
                scroll.reflectScrolledClipView(scroll.contentView)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { dumpWindow() }
        case "scrollup":
            if let textView = findTextView(in: NSApp.windows.first(where: { $0.isVisible })?.contentView),
               let scroll = textView.enclosingScrollView {
                let before = scroll.contentView.bounds.origin.y
                let y = max(0, before - 200)
                scroll.contentView.scroll(to: NSPoint(x: 0, y: y))
                scroll.reflectScrolledClipView(scroll.contentView)
                let after = scroll.contentView.bounds.origin.y
                try? "before=\(before) target=\(y) after=\(after) docH=\(textView.frame.height) insets=\(scroll.contentInsets.bottom) clipH=\(scroll.contentView.bounds.height)\n".write(toFile: "/tmp/w1-scroll.txt", atomically: true, encoding: .utf8)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { dumpWindow() }
        case "probe":
            probeHitTesting()
        case "hittest":
            probeHitTest()
        case let command where command.hasPrefix("appearance "):
            let mode = String(command.dropFirst("appearance ".count))
            if let appearance = AppearanceMode(rawValue: mode) {
                AppState.shared.setAppearance(appearance)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { dumpWindow() }
            }
        case "extend":
            verifyExtend()
        case "returns":
            editorTextView()?.insertText(
                "\n\n\n\n",
                replacementRange: editorTextView()?.selectedRange() ?? NSRange(location: 0, length: 0)
            )
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { dumpWindow() }
        case "metrics":
            reportMetrics()
        case "selectmid":
            if let textView = findTextView(in: NSApp.windows.first(where: { $0.isVisible })?.contentView) {
                let mid = (textView.string as NSString).length / 2
                textView.setSelectedRange(NSRange(location: mid, length: 0))
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { dumpWindow() }
        case let command where command.hasPrefix("resize"):
            let height = Double(command.dropFirst("resize".count).trimmingCharacters(in: .whitespaces)) ?? 900
            if let window = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil }) {
                window.setContentSize(NSSize(width: 760, height: height))
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { dumpWindow() }
        case "focus":
            if let window = NSApp.windows.first(where: { $0.isVisible }) {
                window.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)
                if let textView = findTextView(in: window.contentView) {
                    window.makeFirstResponder(textView)
                }
            }
        case let command where command.hasPrefix("search "):
            AppState.shared.beginGlobalSearch()
            AppState.shared.searchQuery = String(command.dropFirst("search ".count))
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { dumpWindow() }
        case "clearsearch":
            AppState.shared.clearSearch()
        case "activate":
            AppState.shared.reactivate()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { dumpWindow() }
        case "save":
            AppState.shared.forceSave()
        case "close":
            NSApp.keyWindow?.performClose(nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { dumpWindow() }
        case "reopen":
            _ = NSApp.delegate?.applicationShouldHandleReopen?(NSApp, hasVisibleWindows: false)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { dumpWindow() }
        case "yourwriting":
            AppState.shared.openYourWriting()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { dumpWindow() }
        case let command where command.hasPrefix("appearance "):
            if let mode = AppearanceMode(rawValue: String(command.dropFirst("appearance ".count))) {
                AppState.shared.setAppearance(mode)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { dumpWindow() }
        case let command where command.hasPrefix("textsize "):
            if let size = Int(command.dropFirst("textsize ".count)) {
                AppState.shared.setTextSize(size)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { dumpWindow() }
        case let command where command.hasPrefix("spacing "):
            if let preset = LineSpacingPreset(rawValue: String(command.dropFirst("spacing ".count))) {
                AppState.shared.setLineSpacing(preset)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { dumpWindow() }
        case "clickend":
            if let c = EditorCoordinator.current, let tv = c.textView, let lm = tv.layoutManager, let tc = tv.textContainer, let window = tv.window {
                lm.ensureLayout(for: tc)
                let ns = tv.string as NSString
                var wrapEnd = -1
                var usedRect = NSRect.zero
                var fragRect = NSRect.zero
                var glyph = 0
                let total = lm.numberOfGlyphs
                while glyph < total {
                    var range = NSRange()
                    fragRect = lm.lineFragmentRect(forGlyphAt: glyph, effectiveRange: &range)
                    let chars = lm.characterRange(forGlyphRange: range, actualGlyphRange: nil)
                    let lastChar = chars.location + chars.length - 1
                    if lastChar < ns.length - 1 && ns.character(at: lastChar) != 10 {
                        wrapEnd = lastChar + 1
                        usedRect = lm.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
                        break
                    }
                    glyph = NSMaxRange(range)
                }
                var report = "wrapEnd=\(wrapEnd)\n"
                if wrapEnd > 0 {
                    let point = NSPoint(x: usedRect.maxX + tv.textContainerInset.width - 5,
                                        y: fragRect.midY + tv.textContainerInset.height)
                    let inWindow = tv.convert(point, to: nil)
                    let up = NSEvent.mouseEvent(with: .leftMouseUp, location: inWindow, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime + 0.05, windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 0)
                    let down = NSEvent.mouseEvent(with: .leftMouseDown, location: inWindow, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
                    if let up, let down {
                        NSApp.postEvent(up, atStart: false)
                        tv.mouseDown(with: down)
                    }
                    report += "loc=\(tv.selectedRange().location) affinity=\(tv.selectionAffinity.rawValue) (0=upstream,1=downstream)\n"
                }
                window.makeKeyAndOrderFront(nil)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    report += "caretRect=\(tv.lastCaretRect)\n"
                    let nextY = fragRect.maxY + tv.textContainerInset.height + 4
                    let p2 = NSPoint(x: tv.textContainerInset.width + 3, y: nextY)
                    let w2 = tv.convert(p2, to: nil)
                    let up2 = NSEvent.mouseEvent(with: .leftMouseUp, location: w2, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime + 0.05, windowNumber: window.windowNumber, context: nil, eventNumber: 3, clickCount: 1, pressure: 0)
                    let down2 = NSEvent.mouseEvent(with: .leftMouseDown, location: w2, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 2, clickCount: 1, pressure: 1)
                    if let up2, let down2 {
                        NSApp.postEvent(up2, atStart: false)
                        tv.mouseDown(with: down2)
                    }
                    report += "nextLineStart loc=\(tv.selectedRange().location) affinity=\(tv.selectionAffinity.rawValue)\n"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                        report += "caretRect2=\(tv.lastCaretRect)\n"
                        try? report.write(toFile: "/tmp/w1-clickend.txt", atomically: true, encoding: .utf8)
                    }
                }
            }
        case let command where command.hasPrefix("applylang"):
            let raw = command.dropFirst("applylang".count).trimmingCharacters(in: .whitespaces)
            (AppLanguage(rawValue: raw) ?? .system).apply()
        case "relaunch":
            AppRelauncher.restart()
        case "qa-trashother":
            if let other = AppState.shared.pages.first(where: { $0.url != AppState.shared.session.document.fileURL }) {
                AppState.shared.deletePage(other)
            }
        case "qa-ping":
            try? "ping\n".write(toFile: "/tmp/w1-qa-ping.txt", atomically: true, encoding: .utf8)
        case "qa-draftloss":
            AppState.shared.newDraft()
            if let tv = editorTextView() {
                tv.insertText("loss probe A", replacementRange: tv.selectedRange())
            }
            if let seed = AppState.shared.pages.first { AppState.shared.openPage(seed) }
            let names = (try? FileManager.default.contentsOfDirectory(atPath: AppState.shared.store.folderURL.path)) ?? []
            var found = false
            for n in names where n.hasSuffix(".md") {
                let c = (try? String(contentsOf: AppState.shared.store.folderURL.appendingPathComponent(n), encoding: .utf8)) ?? ""
                if c.contains("loss probe A") { found = true }
            }
            try? "draftSwitchLoss=\(!found) files=\(names.count)\n".write(toFile: "/tmp/w1-qa-draftloss.txt", atomically: true, encoding: .utf8)
        case "qa-draftloss-quit":
            AppState.shared.newDraft()
            if let tv = editorTextView() {
                tv.insertText("loss probe Q", replacementRange: tv.selectedRange())
            }
            AppRelauncher.restart()
        case "findviews":
            guard let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible }) else { break }
            var report = "responder=\(window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil") key=\(window.isKeyWindow)\n"
            func walk(_ v: NSView, _ d: Int) {
                if v is NSTextField || v is NSTextView {
                    report += String(repeating: "  ", count: d) + String(describing: type(of: v)) + " hidden=\(v.isHidden) frame=\(v.frame)\n"
                }
                v.subviews.forEach { walk($0, d + 1) }
            }
            window.contentView.map { walk($0, 0) }
            if let field = Self.findField(in: window.contentView) as? NSTextField {
                let ok = window.makeFirstResponder(field)
                report += "makeFirstResponder=\(ok) now=\(window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil")\n"
            }
            try? report.write(toFile: "/tmp/w1-findviews.txt", atomically: true, encoding: .utf8)
        case "focuslog":
            try? CaretTextView.caretLog.suffix(40).joined(separator: "\n").write(toFile: "/tmp/w1-focuslog.txt", atomically: true, encoding: .utf8)
        case "findfocus":
            guard let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible }) else { break }
            var report = ""
            for d in [0.05, 0.2, 0.4, 0.8, 1.2, 1.6] {
                DispatchQueue.main.asyncAfter(deadline: .now() + d) {
                    report += "t=\(d) r=\(window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil") key=\(window.isKeyWindow)\n"
                    if d == 1.6 { try? report.write(toFile: "/tmp/w1-findfocus.txt", atomically: true, encoding: .utf8) }
                }
            }
        case let command where command.hasPrefix("findtype"):
            let text = String(command.dropFirst("findtype".count)).trimmingCharacters(in: .whitespaces)
            guard let field = Self.findField(in: NSApp.windows.first(where: { $0.isVisible })?.contentView) as? NSTextField else { break }
            if let editor = field.currentEditor() as? NSTextView {
                editor.insertText(text, replacementRange: editor.selectedRange())
            } else {
                field.window?.makeFirstResponder(field)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    if let ed = field.currentEditor() as? NSTextView {
                        ed.insertText(text, replacementRange: ed.selectedRange())
                    }
                }
            }
        case let command where command.hasPrefix("clickfindbutton"):
            let idx = Int(String(command.dropFirst("clickfindbutton".count)).trimmingCharacters(in: .whitespaces)) ?? 0
            guard let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible }),
                  let content = window.contentView else { break }
            var buttons: [NSButton] = []
            func walk(_ v: NSView) {
                if let b = v as? NSButton { buttons.append(b) }
                v.subviews.forEach(walk)
            }
            walk(content)
            guard idx < buttons.count else { break }
            let b = buttons[idx]
            let c = b.convert(NSPoint(x: b.bounds.midX, y: b.bounds.midY), to: nil)
            let t = ProcessInfo.processInfo.systemUptime
            if let down = NSEvent.mouseEvent(with: .leftMouseDown, location: c, modifierFlags: [], timestamp: t, windowNumber: window.windowNumber, context: nil, eventNumber: 95, clickCount: 1, pressure: 1),
               let up = NSEvent.mouseEvent(with: .leftMouseUp, location: c, modifierFlags: [], timestamp: t + 0.08, windowNumber: window.windowNumber, context: nil, eventNumber: 96, clickCount: 1, pressure: 0) {
                NSApp.postEvent(down, atStart: false)
                NSApp.postEvent(up, atStart: false)
            }
        case "cursorprobe":
            AppState.shared.openFind()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                guard let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible }),
                      let content = window.contentView else { return }
                NSApp.activate(ignoringOtherApps: true)
                var buttons: [NSButton] = []
                var fields: [NSTextField] = []
                func walk(_ v: NSView) {
                    if let b = v as? NSButton { buttons.append(b) }
                    if let f = v as? NSTextField { fields.append(f) }
                    v.subviews.forEach(walk)
                }
                walk(content)
                var report = "buttons=\(buttons.count) fields=\(fields.count)\n"
                func probe(_ point: NSPoint, _ name: String, _ delay: Double) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                        let t = ProcessInfo.processInfo.systemUptime
                        if let e = NSEvent.mouseEvent(with: .mouseMoved, location: point, modifierFlags: [], timestamp: t, windowNumber: window.windowNumber, context: nil, eventNumber: 90, clickCount: 0, pressure: 0) {
                            NSApp.postEvent(e, atStart: false)
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            let cur = NSCursor.current
                            report += "\(name): hand=\(cur === NSCursor.pointingHand) arrow=\(cur === NSCursor.arrow) ibeam=\(cur === NSCursor.iBeam)\n"
                            if name == "icon" {
                                try? report.write(toFile: "/tmp/w1-cursorprobe.txt", atomically: true, encoding: .utf8)
                            }
                        }
                    }
                }
                if let b = buttons.first {
                    let c = b.convert(NSPoint(x: b.bounds.midX, y: b.bounds.midY), to: nil)
                    probe(c, "button", 1.6)
                }
                if let f = fields.first {
                    let c = f.convert(NSPoint(x: f.bounds.midX, y: f.bounds.midY), to: nil)
                    report += "fieldFrame=\(f.frame) hit=\(String(describing: type(of: content.hitTest(c))))\n"
                    probe(c, "field", 2.4)
                }
                let barPoint = NSPoint(x: 40, y: window.frame.height - 45)
                probe(barPoint, "icon", 3.2)
            }
        case let command where command.hasPrefix("typeloop"):
            let parts = String(command.dropFirst("typeloop".count)).split(separator: " ")
            let n = Int(parts.first ?? "20") ?? 20
            let ch = parts.count > 1 ? String(parts[1]) : "x"
            guard let tv = Self.findTextView(in: NSApp.windows.first(where: { $0.isVisible })?.contentView) else { break }
            tv.setSelectedRange(NSRange(location: (tv.string as NSString).length, length: 0))
            for i in 0..<n {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3 * Double(i)) {
                    tv.insertText(ch, replacementRange: tv.selectedRange())
                }
            }
        case "cleartv":
            if let tv = Self.findTextView(in: NSApp.windows.first(where: { $0.isVisible })?.contentView) {
                tv.string = ""
            }
        case "savestate":
            let report = "error=\(AppState.shared.saveErrorMessage ?? "nil") tvLen=\(Self.findTextView(in: NSApp.windows.first(where: { $0.isVisible })?.contentView)?.string.count ?? -1)\n"
            try? report.write(toFile: "/tmp/w1-savestate.txt", atomically: true, encoding: .utf8)
        case "conflictlog":
            try? CaretTextView.caretLog.filter { $0.hasPrefix("extcheck") }.suffix(30).joined(separator: "\n").write(toFile: "/tmp/w1-conflictlog.txt", atomically: true, encoding: .utf8)
        case "perfreport":
            var report = ""
            for i in 0..<3 {
                let t0 = Date()
                let pages = PageLibrary.scan(folderURL: AppState.shared.store.folderURL, startHour: AppState.shared.dayStartHour)
                report += "scan\(i)=\(String(format: "%.1f", Date().timeIntervalSince(t0) * 1000))ms pages=\(pages.count)\n"
            }
            var info = mach_task_basic_info()
            var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
            let kr = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                    task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
                }
            }
            report += "mem=\(kr == KERN_SUCCESS ? Int(info.resident_size) / 1048576 : -1)MB\n"
            try? report.write(toFile: "/tmp/w1-perfreport.txt", atomically: true, encoding: .utf8)
        case "perfloop":
            guard let tv = Self.findTextView(in: NSApp.windows.first(where: { $0.isVisible })?.contentView) else { break }
            tv.setSelectedRange(NSRange(location: (tv.string as NSString).length, length: 0))
            let t0 = Date()
            for _ in 0..<100 {
                tv.insertText("x", replacementRange: tv.selectedRange())
            }
            let ms = Date().timeIntervalSince(t0) * 1000
            try? "insert100=\(String(format: "%.1f", ms))ms\n".write(toFile: "/tmp/w1-perfloop.txt", atomically: true, encoding: .utf8)
        case "perfsidebar":
            let t0 = Date()
            AppState.shared.openYourWriting()
            let ms = Date().timeIntervalSince(t0) * 1000
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                try? "openSidebar=\(String(format: "%.1f", ms))ms\n".write(toFile: "/tmp/w1-perfsidebar.txt", atomically: true, encoding: .utf8)
            }
        case "vanishlog":
            try? CaretTextView.caretLog.filter { $0.hasPrefix("vanished") || $0.hasPrefix("check") }.joined(separator: "\n").write(toFile: "/tmp/w1-vanishlog.txt", atomically: true, encoding: .utf8)
        case "sessionpath":
            let report = "doc=\(AppState.shared.session.document.fileURL.lastPathComponent) folder=\(AppState.shared.store.folderURL.path) accessible=\(AppState.shared.folderAccessible) draft=\(AppState.shared.session.isDraft) tvLen=\(Self.findTextView(in: NSApp.windows.first(where: { $0.isVisible })?.contentView)?.string.count ?? -1)\n"
            try? report.write(toFile: "/tmp/w1-sessionpath\(ProcessInfo.processInfo.environment["W1_CMD_SUFFIX"] ?? "").txt", atomically: true, encoding: .utf8)
        case "findopen":
            AppState.shared.openFind()
        case let command where command.hasPrefix("findquery"):
            let q = String(command.dropFirst("findquery".count))
            AppState.shared.findQuery = q
            AppState.shared.refreshFindMatches(resetIndex: true)
        case "findnext":
            AppState.shared.findNext()
        case "findprev":
            AppState.shared.findPrevious()
        case "findclose":
            AppState.shared.closeFind()
        case "findstate":
            let tv = Self.findTextView(in: NSApp.windows.first(where: { $0.isVisible })?.contentView)
            let report = "visible=\(AppState.shared.findVisible) query=\(AppState.shared.findQuery) count=\(AppState.shared.findMatches.count) index=\(AppState.shared.findIndex) label=\(AppState.shared.findCountLabel) tvLen=\(tv?.string.count ?? -1) queryDebug=\(AppState.shared.findQuery.debugDescription) responder=\(tv?.window?.firstResponder.map { String(describing: type(of: $0)) } ?? "nil") caret=\(AppState.shared.session.cursorLocation) scroll=\(Int(AppState.shared.session.scrollY))\n"
            try? report.write(toFile: "/tmp/w1-findstate.txt", atomically: true, encoding: .utf8)
        case let command where command.hasPrefix("rightclick "):
            let parts = command.split(separator: " ")
            guard parts.count == 3, let x = Double(parts[1]), let y = Double(parts[2]),
                  let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible }) else { break }
            let location = NSPoint(x: x, y: window.frame.height - y)
            let t = ProcessInfo.processInfo.systemUptime
            for type in [NSEvent.EventType.rightMouseDown, .rightMouseUp] {
                if let event = NSEvent.mouseEvent(with: type, location: location, modifierFlags: [], timestamp: t, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) {
                    NSApp.postEvent(event, atStart: false)
                }
            }
            if let button = window.standardWindowButton(.closeButton) {
                try? "window=\(window.frame) close=\(button.frame)\n".write(toFile: "/tmp/w1-clickmap.txt", atomically: true, encoding: .utf8)
            }
        case let command where command.hasPrefix("fav "):
            let name = String(command.dropFirst(4)).trimmingCharacters(in: .whitespaces)
            if let page = AppState.shared.pages.first(where: { $0.url.lastPathComponent == name }) {
                AppState.shared.toggleFavorite(page)
            }
        // Physical cursor hover pre-highlights an item, so park the cursor away
        // from the menu first; N down-arrows then Return select item N.
        case let command where command.hasPrefix("menukey"):
            let downs = Int(command.dropFirst("menukey".count).trimmingCharacters(in: .whitespaces)) ?? 1
            guard let menu = NSApp.windows.first(where: { String(describing: type(of: $0)).contains("MenuWindow") }) else { break }
            let t = ProcessInfo.processInfo.systemUptime
            var keys = Array(repeating: (UInt16(125), "\u{f900}"), count: max(1, downs))
            keys.append((UInt16(36), "\r"))
            for (code, chars) in keys {
                for type in [NSEvent.EventType.keyDown, .keyUp] {
                    if let event = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: t, windowNumber: menu.windowNumber, context: nil, characters: chars, charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code) {
                        NSApp.postEvent(event, atStart: false)
                    }
                }
            }
        case let command where command.hasPrefix("findkey"):
            let kind = String(command.dropFirst("findkey".count)).trimmingCharacters(in: .whitespaces)
            guard let window = (NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible })) else { break }
            let shift = kind == "shiftreturn"
            let code: UInt16 = kind == "escape" ? 53 : 36
            let t = ProcessInfo.processInfo.systemUptime
            let down = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: shift ? [.shift] : [], timestamp: t, windowNumber: window.windowNumber, context: nil, characters: kind == "escape" ? "\u{1b}" : "\r", charactersIgnoringModifiers: kind == "escape" ? "\u{1b}" : "\r", isARepeat: false, keyCode: code)
            let up = NSEvent.keyEvent(with: .keyUp, location: .zero, modifierFlags: shift ? [.shift] : [], timestamp: t + 0.02, windowNumber: window.windowNumber, context: nil, characters: kind == "escape" ? "\u{1b}" : "\r", charactersIgnoringModifiers: kind == "escape" ? "\u{1b}" : "\r", isARepeat: false, keyCode: code)
            let pre = window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil"
            let preLen = (Self.findTextView(in: window.contentView)?.string.count) ?? -1
            if let down, let up {
                NSApp.postEvent(down, atStart: false)
                NSApp.postEvent(up, atStart: false)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                let post = window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil"
                let postLen = (Self.findTextView(in: window.contentView)?.string.count) ?? -1
                try? "pre=\(pre) preLen=\(preLen) post=\(post) postLen=\(postLen)\n".write(toFile: "/tmp/w1-findkey.txt", atomically: true, encoding: .utf8)
            }
        case let command where command.hasPrefix("findshot"):
            let q = String(command.dropFirst("findshot".count)).trimmingCharacters(in: .whitespaces)
            AppState.shared.openFind()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                AppState.shared.findQuery = q.isEmpty ? "the" : q
                AppState.shared.refreshFindMatches(resetIndex: true)
                if let field = Self.findField(in: NSApp.windows.first(where: { $0.isVisible })?.contentView) as? NSTextField,
                   let editor = field.currentEditor() {
                    editor.selectedRange = NSRange(location: (editor.string as NSString).length, length: 0)
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { dumpWindow() }
            }
        case "qa-esc":
            AppState.shared.openYourWriting()
            AppState.shared.openFind()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                guard let window = editorTextView()?.window ?? NSApp.keyWindow else { return }
                let t = ProcessInfo.processInfo.systemUptime
                let down = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: t, windowNumber: window.windowNumber, context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53)
                let up = NSEvent.keyEvent(with: .keyUp, location: .zero, modifierFlags: [], timestamp: t + 0.02, windowNumber: window.windowNumber, context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53)
                if let down, let up {
                    NSApp.postEvent(down, atStart: false)
                    NSApp.postEvent(up, atStart: false)
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    let tv = editorTextView()
                    let report = "sidebar=\(AppState.shared.sidebarVisible) findBar=\((tv.flatMap { Self.findBarOpen($0) } ?? false))\n"
                    try? report.write(toFile: "/tmp/w1-qa-esc.txt", atomically: true, encoding: .utf8)
                }
            }
        case let command where command.hasPrefix("qa-openpage"):
            let idx = Int(command.dropFirst("qa-openpage".count).trimmingCharacters(in: .whitespaces)) ?? 0
            let pages = AppState.shared.pages
            if idx < pages.count { AppState.shared.openPage(pages[idx]) }
        case "qa-sort2":
            let store = AppState.shared.store
            AppState.shared.newDraft()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                editorTextView()?.insertText("alpha page", replacementRange: NSRange(location: 0, length: 0))
                AppState.shared.autosave.saveNow()
                AppState.shared.newDraft()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    editorTextView()?.insertText("beta page", replacementRange: NSRange(location: 0, length: 0))
                    AppState.shared.autosave.saveNow()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        if let alpha = AppState.shared.pages.first(where: { $0.content.contains("alpha page") }) {
                            AppState.shared.openPage(alpha)
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            if let tv = editorTextView() {
                                tv.setSelectedRange(NSRange(location: (tv.string as NSString).length, length: 0))
                                tv.insertText(" touched last", replacementRange: tv.selectedRange())
                            }
                            AppState.shared.autosave.saveNow()
                            AppState.shared.refreshPages()
                            let order = AppState.shared.pages.map { "\($0.title.text)|\(Int($0.modified.timeIntervalSince1970))" }.joined(separator: " ; ")
                            try? "order=\(order)\n".write(toFile: "/tmp/w1-qa-sort2.txt", atomically: true, encoding: .utf8)
                        }
                    }
                }
            }
        case "qa-sort":
            let store = AppState.shared.store
            AppState.shared.newDraft()
            editorTextView()?.insertText("first page", replacementRange: NSRange(location: 0, length: 0))
            AppState.shared.autosave.saveNow()
            AppState.shared.newDraft()
            editorTextView()?.insertText("second page", replacementRange: NSRange(location: 0, length: 0))
            AppState.shared.autosave.saveNow()
            let first = AppState.shared.pages.first { $0.content.contains("first page") }
            if let first { AppState.shared.openPage(first) }
            editorTextView()?.insertText(" edited", replacementRange: editorTextView()?.selectedRange() ?? NSRange(location: 0, length: 0))
            AppState.shared.autosave.saveNow()
            AppState.shared.refreshPages()
            let order = AppState.shared.pages.map { "\($0.title.text)|\($0.modified.timeIntervalSince1970)" }.joined(separator: " ; ")
            try? "order=\(order)\n".write(toFile: "/tmp/w1-qa-sort.txt", atomically: true, encoding: .utf8)
        case "qa-emptycaret":
            AppState.shared.newDraft()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                editorTextView()?.window?.makeFirstResponder(editorTextView())
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    let draws = CaretTextView.caretLog.filter { $0.hasPrefix("draw") }.count
                    try? "alive=true drawCalls=\(draws)\n".write(toFile: "/tmp/w1-qa-emptycaret.txt", atomically: true, encoding: .utf8)
                }
            }
        case "qa-select":
            guard let tv = editorTextView(), let window = tv.window else { break }
            tv.string = "The quick brown fox jumps"
            let lm = tv.layoutManager!
            lm.ensureLayout(for: tv.textContainer!)
            let glyph = lm.glyphIndexForCharacter(at: 4)
            var r = NSRange()
            let rect = lm.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: tv.textContainer!)
            let center = NSPoint(x: rect.midX + tv.textContainerInset.width, y: rect.midY + tv.textContainerInset.height)
            let inWin = tv.convert(center, to: nil)
            func post(_ type: NSEvent.EventType, _ click: Int, _ at: NSPoint, _ n: Int) {
                let t = ProcessInfo.processInfo.systemUptime
                if let e = NSEvent.mouseEvent(with: type, location: at, modifierFlags: [], timestamp: t, windowNumber: window.windowNumber, context: nil, eventNumber: n, clickCount: click, pressure: type == .leftMouseDown ? 1 : 0) {
                    NSApp.postEvent(e, atStart: false)
                }
            }
            post(.leftMouseDown, 2, inWin, 40)
            post(.leftMouseUp, 2, inWin, 41)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                var report = "dblclick sel=\(tv.selectedRange()) text=\((tv.string as NSString).substring(with: tv.selectedRange()))\n"
                let start = NSPoint(x: tv.textContainerInset.width + 2, y: rect.midY + tv.textContainerInset.height)
                let end = NSPoint(x: tv.textContainerInset.width + 120, y: rect.midY + tv.textContainerInset.height)
                let wStart = tv.convert(start, to: nil)
                let wEnd = tv.convert(end, to: nil)
                post(.leftMouseDown, 1, wStart, 42)
                for i in 1...4 {
                    let p = NSPoint(x: wStart.x + (wEnd.x - wStart.x) * CGFloat(i) / 4, y: wStart.y)
                    if let e = NSEvent.mouseEvent(with: .leftMouseDragged, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 43 + i, clickCount: 1, pressure: 1) {
                        NSApp.postEvent(e, atStart: false)
                    }
                }
                post(.leftMouseUp, 1, wEnd, 48)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    report += "drag sel=\(tv.selectedRange())\n"
                    tv.selectAll(nil)
                    report += "selectAll len=\(tv.selectedRange().length) total=\((tv.string as NSString).length)\n"
                    try? report.write(toFile: "/tmp/w1-qa-select.txt", atomically: true, encoding: .utf8)
                }
            }
        case "qa-undo":
            if let tv = editorTextView() {
                tv.selectAll(nil)
                tv.insertText("abc", replacementRange: tv.selectedRange())
                AppState.shared.undoLast()
                var report = "afterUndo=\(tv.string)\n"
                AppState.shared.redoLast()
                report += "afterRedo=\(tv.string)\n"
                try? report.write(toFile: "/tmp/w1-qa-undo.txt", atomically: true, encoding: .utf8)
            }
        case let command where command.hasPrefix("qa-external"):
            let dirty = command.hasSuffix("dirty")
            if dirty {
                editorTextView()?.insertText(" local edit", replacementRange: editorTextView()?.selectedRange() ?? NSRange(location: 0, length: 0))
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                let url = AppState.shared.session.document.fileURL
                let disk = (try? String(contentsOf: url, encoding: .utf8)) ?? "<missing>"
                let names = (try? FileManager.default.contentsOfDirectory(atPath: AppState.shared.store.folderURL.path)) ?? []
                let conflicts = names.filter { $0.contains("conflict") }
                let report = "dirty=\(dirty) session=\(AppState.shared.session.text.suffix(24)) disk=\(disk.suffix(24)) conflicts=\(conflicts)\n"
                try? report.write(toFile: "/tmp/w1-qa-external.txt", atomically: true, encoding: .utf8)
            }
        case let command where command.hasPrefix("qa-resize"):
            let parts = command.dropFirst("qa-resize".count).split(separator: "x")
            if parts.count == 2, let w = Double(parts[0]), let h = Double(parts[1]) {
                NSApp.windows.first(where: { $0.isVisible && $0.styleMask.contains(.titled) })?.setContentSize(NSSize(width: w, height: h))
            }
        case let command where command.hasPrefix("qa-scrollto"):
            let y = Double(command.dropFirst("qa-scrollto".count).trimmingCharacters(in: .whitespaces)) ?? 0
            if let tv = editorTextView(), let scroll = tv.enclosingScrollView {
                scroll.contentView.scroll(to: NSPoint(x: 0, y: y))
                scroll.reflectScrolledClipView(scroll.contentView)
            }
        case "qa-selectend":
            if let tv = editorTextView() {
                tv.setSelectedRange(NSRange(location: (tv.string as NSString).length, length: 0))
            }
        case "qa-latency":
            if let tv = editorTextView() {
                tv.string = ""
                let t0 = Date()
                for _ in 0..<300 {
                    tv.insertText("x", replacementRange: tv.selectedRange())
                }
                let ms = Date().timeIntervalSince(t0) * 1000
                tv.string = ""
                try? "insert300ms=\(String(format: "%.1f", ms))\n".write(toFile: "/tmp/w1-qa-latency.txt", atomically: true, encoding: .utf8)
            }
        case let command where command.hasPrefix("qa-gsearch"):
            let q = command.dropFirst("qa-gsearch".count).trimmingCharacters(in: .whitespaces)
            AppState.shared.beginGlobalSearch()
            AppState.shared.searchQuery = q.isEmpty ? "probe" : q
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                let hits = AppState.shared.pages.filter { $0.content.contains(q) }.count
                try? "hits=\(hits) sidebar=\(AppState.shared.sidebarVisible) requested=\(AppState.shared.searchRequested)\n".write(toFile: "/tmp/w1-qa-gsearch.txt", atomically: true, encoding: .utf8)
            }
        case "qa-tw":
            if let tv = editorTextView(), let scroll = tv.enclosingScrollView {
                let clip = scroll.contentView.bounds.height
                let y = scroll.contentView.bounds.origin.y
                let lm = tv.layoutManager!
                lm.ensureLayout(for: tv.textContainer!)
                let g = lm.glyphRange(forCharacterRange: tv.selectedRange(), actualCharacterRange: nil)
                let caret = lm.boundingRect(forGlyphRange: g, in: tv.textContainer!).minY + tv.textContainerInset.height
                let maxY = max(0, tv.frame.height + scroll.contentInsets.bottom - clip)
                let target = caret - clip * AppState.shared.configuration.fullscreenCaretFraction
                try? "fullscreen=\(AppState.shared.isFullscreen) frac=\(String(format: "%.2f", (caret - y) / clip)) y=\(Int(y)) clip=\(Int(clip)) caret=\(Int(caret)) frameH=\(Int(tv.frame.height)) bottom=\(Int(scroll.contentInsets.bottom)) maxY=\(Int(maxY)) target=\(Int(target))\n".write(toFile: "/tmp/w1-qa-tw.txt", atomically: true, encoding: .utf8)
            }
        case "qa-findbar3":
            AppState.shared.openFind()
            guard let tv = editorTextView(), let window = tv.window else { break }
            var report = ""
            for delay in [0.1, 0.2, 0.3, 0.5, 0.8, 1.2] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    report += "t=\(delay) responder=\(window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil")\n"
                    if delay == 1.2 {
                        try? report.write(toFile: "/tmp/w1-qa-findbar3.txt", atomically: true, encoding: .utf8)
                    }
                }
            }
        case "qa-findbar2":
            AppState.shared.openFind()
            guard let tv = editorTextView(), let window = tv.window, let scroll = tv.enclosingScrollView else { break }
            var report = "immediate responder=\(window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil")\n"
            report += "subviews=" + scroll.subviews.map { "\(type(of: $0)):\($0.frame)" }.joined(separator: ",") + "\n"
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                report += "later responder=\(window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil")\n"
                if let field = Self.findField(in: scroll) {
                    let ok = window.makeFirstResponder(field)
                    report += "makeFirstResponder=\(ok) responder=\(window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil") field=\(type(of: field))\n"
                } else {
                    report += "no field\n"
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    report += "final responder=\(window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil")\n"
                    try? report.write(toFile: "/tmp/w1-qa-findbar2.txt", atomically: true, encoding: .utf8)
                }
            }
        case "fontprobe":
            if let c = EditorCoordinator.current, let tv = c.textView {
                var report = ""
                for prefix in ["", "中文测试\n"] {
                    tv.string = ""
                    tv.insertText(prefix + "Why I created w.1? ", replacementRange: NSRange(location: 0, length: 0))
                    tv.insertText("ddd", replacementRange: tv.selectedRange())
                    let ns = tv.string as NSString
                    let oldFont = tv.textStorage?.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
                    let newFont = tv.textStorage?.attribute(.font, at: ns.length - 1, effectiveRange: nil) as? NSFont
                    let typeFont = tv.typingAttributes[.font] as? NSFont
                    report += "prefix=\(prefix.isEmpty ? "en" : "mixed") old=\(oldFont?.fontName ?? "?")@\(oldFont?.pointSize ?? 0) new=\(newFont?.fontName ?? "?")@\(newFont?.pointSize ?? 0) typing=\(typeFont?.fontName ?? "?")@\(typeFont?.pointSize ?? 0) context=\(AppState.shared.scriptContext)\n"
                }
                tv.string = ""
                tv.insertText("Why I created w.1? ", replacementRange: NSRange(location: 0, length: 0))
                tv.insertText("中文", replacementRange: tv.selectedRange())
                let ns2 = tv.string as NSString
                let cjkNew = tv.textStorage?.attribute(.font, at: ns2.length - 1, effectiveRange: nil) as? NSFont
                report += "cjkInEnDoc new=\(cjkNew?.fontName ?? "?")@\(cjkNew?.pointSize ?? 0)\n"
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    try? report.write(toFile: "/tmp/w1-fontprobe.txt", atomically: true, encoding: .utf8)
                }
            }
        case let command where command.hasPrefix("caretheight"):
            let onlyEnglish = command.hasSuffix(" en")
            let onlyCJK = command.hasSuffix(" zh")
            if let c = EditorCoordinator.current, let tv = c.textView, let lm = tv.layoutManager, let tc = tv.textContainer {
                var report = ""
                for sample in (onlyEnglish ? ["I believe focus is a very in"] : (onlyCJK ? ["中文段落测试句子"] : ["I believe focus is a very in", "中文段落测试句子"])) {
                    tv.string = ""
                    tv.insertText(sample, replacementRange: NSRange(location: 0, length: 0))
                    lm.ensureLayout(for: tc)
                    tv.setSelectedRange(NSRange(location: (sample as NSString).length, length: 0))
                    let glyph = lm.glyphIndexForCharacter(at: (sample as NSString).length - 1)
                    var r = NSRange()
                    let frag = lm.lineFragmentRect(forGlyphAt: glyph, effectiveRange: &r)
                    let used = lm.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
                    let font = (tv.typingAttributes[.font] as? NSFont) ?? tv.font
                    let style = tv.typingAttributes[.paragraphStyle] as? NSParagraphStyle
                    report += "sample=\(sample.prefix(6)) context=\(AppState.shared.scriptContext) caret=\(tv.lastCaretRect) fragH=\(frag.height) usedH=\(used.height) font=\(font?.fontName ?? "?") \(font?.pointSize ?? 0) defaultLineH=\(lm.defaultLineHeight(for: font ?? NSFont.systemFont(ofSize: 19))) lineSpacing=\(style?.lineSpacing ?? -1) minH=\(style?.minimumLineHeight ?? -1) maxH=\(style?.maximumLineHeight ?? -1)\n"
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    lm.ensureLayout(for: tc)
                    let len = (tv.string as NSString).length
                    let g = lm.glyphIndexForCharacter(at: max(0, len - 1))
                    var rr = NSRange()
                    let f2 = lm.lineFragmentRect(forGlyphAt: g, effectiveRange: &rr)
                    let u2 = lm.lineFragmentUsedRect(forGlyphAt: g, effectiveRange: nil)
                    let runFont = tv.textStorage?.attribute(.font, at: max(0, len - 1), effectiveRange: nil) as? NSFont
                    let typeFont = tv.typingAttributes[.font] as? NSFont
                    report += "after: fragH=\(f2.height) usedH=\(u2.height) runFont=\(runFont?.fontName ?? "?") typeFont=\(typeFont?.fontName ?? "?") caret=\(tv.lastCaretRect)\n"
                    try? report.write(toFile: "/tmp/w1-caretheight.txt", atomically: true, encoding: .utf8)
                }
            }
        case "typeprobe":
            if let c = EditorCoordinator.current, let tv = c.textView {
                tv.string = "中文段落。\nWhy I created w"
                var report = ""
                tv.setSelectedRange(NSRange(location: (tv.string as NSString).length, length: 0))
                tv.insertText(".", replacementRange: tv.selectedRange())
                report += "englishTail=\((tv.string as NSString).substring(from: (tv.string as NSString).length - 1))\n"
                tv.setSelectedRange(NSRange(location: 5, length: 0))
                tv.insertText(".", replacementRange: tv.selectedRange())
                report += "cjkTail=\((tv.string as NSString).substring(with: NSRange(location: 5, length: 1)))\n"
                tv.string = "中文段落。\n\n"
                tv.setSelectedRange(NSRange(location: (tv.string as NSString).length, length: 0))
                tv.insertText(".", replacementRange: tv.selectedRange())
                report += "emptyParaAfterCJK=\((tv.string as NSString).substring(from: (tv.string as NSString).length - 1))\n"
                tv.string = "中文段落\u{2028}Why I created w"
                tv.setSelectedRange(NSRange(location: (tv.string as NSString).length, length: 0))
                tv.insertText(".", replacementRange: tv.selectedRange())
                report += "softBreakEnglishTail=\((tv.string as NSString).substring(from: (tv.string as NSString).length - 1))\n"
                tv.string = "中文段落\u{2028}"
                tv.setSelectedRange(NSRange(location: (tv.string as NSString).length, length: 0))
                tv.insertText(".", replacementRange: tv.selectedRange())
                report += "softBreakEmptyTail=\((tv.string as NSString).substring(from: (tv.string as NSString).length - 1))\n"
                tv.string = "中文段落。\nWhy I created w"
                tv.setSelectedRange(NSRange(location: (tv.string as NSString).length, length: 0))
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(".", forType: .string)
                tv.paste(nil)
                report += "pasted=\((tv.string as NSString).substring(from: (tv.string as NSString).length - 1))\n"
                try? report.write(toFile: "/tmp/w1-typeprobe.txt", atomically: true, encoding: .utf8)
            }
        case "helpurl":
            let lang = Bundle.main.preferredLocalizations.first ?? "en"
            let a = Bundle.main.url(forResource: "HELP", withExtension: "md", subdirectory: nil, localization: lang)
            let b = Bundle.main.url(forResource: "HELP", withExtension: "md")
            let report = "lang=\(lang) localized=\(String(describing: a?.path)) plain=\(String(describing: b?.path))\n"
            try? report.write(toFile: "/tmp/w1-helpurl.txt", atomically: true, encoding: .utf8)
        case "langstate":
            let report = "stored=\(AppLanguage.stored.rawValue) running=\(AppLanguage.running.rawValue) effective=\(AppLanguage.effective.rawValue) needsRestart=\(AppLanguage.needsRestart) preferred=\(Bundle.main.preferredLocalizations)\n"
            try? report.write(toFile: "/tmp/w1-langstate.txt", atomically: true, encoding: .utf8)
        case "caretlog":
            let log = CaretTextView.caretLog.joined(separator: "\n") + "\n"
            try? log.write(toFile: "/tmp/w1-caretlog.txt", atomically: true, encoding: .utf8)
        case "realevent":
            if let c = EditorCoordinator.current, let tv = c.textView, let lm = tv.layoutManager, let tc = tv.textContainer, let window = tv.window {
                lm.ensureLayout(for: tc)
                let ns = tv.string as NSString
                var glyph = 0
                var usedRect = NSRect.zero
                var fragRect = NSRect.zero
                var found = false
                while glyph < lm.numberOfGlyphs {
                    var range = NSRange()
                    fragRect = lm.lineFragmentRect(forGlyphAt: glyph, effectiveRange: &range)
                    let chars = lm.characterRange(forGlyphRange: range, actualGlyphRange: nil)
                    let lastChar = chars.location + chars.length - 1
                    if lastChar < ns.length - 1 && ns.character(at: lastChar) != 10 {
                        usedRect = lm.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
                        found = true
                        break
                    }
                    glyph = NSMaxRange(range)
                }
                if found {
                    CaretTextView.caretLog.removeAll()
                    window.makeKeyAndOrderFront(nil)
                    NSApp.activate(ignoringOtherApps: true)
                    let point = NSPoint(x: usedRect.maxX + tv.textContainerInset.width - 5,
                                        y: fragRect.midY + tv.textContainerInset.height)
                    let inWindow = tv.convert(point, to: nil)
                    let t = ProcessInfo.processInfo.systemUptime
                    let down = NSEvent.mouseEvent(with: .leftMouseDown, location: inWindow, modifierFlags: [], timestamp: t, windowNumber: window.windowNumber, context: nil, eventNumber: 10, clickCount: 1, pressure: 1)
                    let up = NSEvent.mouseEvent(with: .leftMouseUp, location: inWindow, modifierFlags: [], timestamp: t + 0.1, windowNumber: window.windowNumber, context: nil, eventNumber: 11, clickCount: 1, pressure: 0)
                    if let down, let up {
                        NSApp.postEvent(down, atStart: false)
                        NSApp.postEvent(up, atStart: false)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        let report = "loc=\(tv.selectedRange().location) aff=\(tv.selectionAffinity.rawValue) caretRect=\(tv.lastCaretRect)\n" + CaretTextView.caretLog.joined(separator: "\n") + "\n"
                        try? report.write(toFile: "/tmp/w1-realevent.txt", atomically: true, encoding: .utf8)
                    }
                }
            }
        case "clickprobe":
            if let c = EditorCoordinator.current, let tv = c.textView {
                let y = tv.textContainerInset.height + 10
                var report = "frameW=\(tv.frame.width) insetW=\(tv.textContainerInset.width)\n"
                for x in [tv.frame.width - 6, tv.frame.width - 2, tv.textContainerInset.width + 2] {
                    let idx = tv.characterIndexForInsertion(at: NSPoint(x: x, y: y))
                    report += "x=\(x) -> index=\(idx)\n"
                }
                try? report.write(toFile: "/tmp/w1-click.txt", atomically: true, encoding: .utf8)
            }
        case "typeq":
            if let tv = editorTextView() {
                tv.insertText("?", replacementRange: tv.selectedRange())
            }
        case "lastline":
            if let c = EditorCoordinator.current, let lm = c.textView.layoutManager, let tc = c.textView.textContainer {
                let ns = c.textView.string as NSString
                let last = ns.range(of: "\n", options: .backwards, range: NSRange(location: 0, length: max(0, ns.length - 1)))
                let start = last.location == NSNotFound ? 0 : last.location + 1
                let range = NSRange(location: start, length: ns.length - start)
                let sub = ns.substring(with: range)
                var report = "line=[\(sub)]\n"
                let glyphRange = lm.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
                lm.enumerateLineFragments(forGlyphRange: glyphRange) { _, _, _, fragGlyphRange, _ in
                    let runs = CTLineGetGlyphRuns(CTLineCreateWithAttributedString(c.textView.textStorage!.attributedSubstring(from: lm.characterRange(forGlyphRange: fragGlyphRange, actualGlyphRange: nil)))) as NSArray
                    for case let r as CTRun in runs {
                        let rr = CTRunGetStringRange(r)
                        let attrs = CTRunGetAttributes(r) as NSDictionary
                        let font = attrs[kCTFontAttributeName as String] as! CTFont
                        let name = CTFontCopyPostScriptName(font) as String
                        var adv = [CGSize](repeating: .zero, count: rr.length)
                        CTRunGetAdvances(r, CFRange(location: 0, length: rr.length), &adv)
                        let s2 = (c.textView.string as NSString).substring(with: NSRange(location: rr.location, length: rr.length))
                        report += "  run[\(s2)] font=\(name) advances=\(adv.map { String(format: "%.1f", $0.width) })\n"
                    }
                }
                try? report.write(toFile: "/tmp/w1-lastline.txt", atomically: true, encoding: .utf8)
            }
        case "measure":
            let config = AppState.shared.configuration
            let sample = "屋子还睡着。我在闹钟之前醒来，躺了一会儿"
            var report = ""
            let bare = NSAttributedString(string: sample, attributes: [.font: config.font])
            let styled = NSMutableAttributedString(string: sample, attributes: [
                .font: config.font,
                .paragraphStyle: config.paragraphStyle(for: .cjk)
            ])
            styled.addAttribute(ScriptContext.languageKey, value: "zh-Hans", range: NSRange(location: 0, length: sample.count))
            let plainSongti = NSAttributedString(string: sample, attributes: [.font: NSFont(name: "Songti SC", size: 19) ?? config.font])
            let serifNoCascade = NSAttributedString(string: sample, attributes: [.font: NSFont(descriptor: NSFont.systemFont(ofSize: 19).fontDescriptor.withDesign(.serif) ?? NSFont.systemFont(ofSize: 19).fontDescriptor, size: 19) ?? config.font])
            for (name, attr) in [("bare", bare), ("styled", styled), ("plainSongti", plainSongti), ("serifNoCascade", serifNoCascade)] {
                let line = CTLineCreateWithAttributedString(attr)
                report += "\(name) width=\(CTLineGetTypographicBounds(line, nil, nil, nil))\n"
                let runs = CTLineGetGlyphRuns(line) as NSArray
                for case let run as CTRun in runs {
                    let r = CTRunGetStringRange(run)
                    var advances = [CGSize](repeating: .zero, count: r.length)
                    CTRunGetAdvances(run, CFRange(location: 0, length: r.length), &advances)
                    let sub = (sample as NSString).substring(with: NSRange(location: r.location, length: r.length))
                    report += "  run[\(sub)] advances=\(advances.map { String(format: "%.1f", $0.width) })\n"
                }
            }
            try? report.write(toFile: "/tmp/w1-measure.txt", atomically: true, encoding: .utf8)
        case "plainattrs":
            if let c = EditorCoordinator.current {
                let colors = EditorColors.resolve(for: NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light)
                let attrs = AppState.shared.configuration.typingAttributes(colors: colors, context: AppState.shared.scriptContext)
                c.textView.textStorage?.setAttributes(attrs, range: NSRange(location: 0, length: c.textView.string.count))
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { dumpWindow() }
        case "audit":
            let findings = MultilingualAudit.run()
            let report = MultilingualAudit.report(findings)
            try? report.write(toFile: "/tmp/w1-audit.md", atomically: true, encoding: .utf8)
        case "desync":
            AppState.shared.session.updateText("")
        case "hide":
            NSApp.hide(nil)
        case "tvstate":
            var report = "no coordinator"
            if let c = EditorCoordinator.current {
                report = "tvLen=\(c.textView.string.count) sel=\(c.textView.selectedRange().location) loaded=\(String(describing: c.loadedLoadID)) session=\(AppState.shared.session.loadID) sessionLen=\(AppState.shared.session.text.count) tvIdentity=\(ObjectIdentifier(c.textView))"
            report += " | docViewIsTV=\(c.scrollView.documentView === c.textView) tvWindow=\(c.textView.window != nil) hidden=\(c.textView.isHidden) frame=\(c.textView.frame) containerW=\(c.textView.textContainer?.containerSize.width ?? -1) lm=\(c.textView.layoutManager != nil) glyphs=\(c.textView.layoutManager?.numberOfGlyphs ?? -1) storageLen=\(c.textView.textStorage?.length ?? -1) lmStorageSame=\(c.textView.layoutManager?.textStorage === c.textView.textStorage) tcLM=\(c.textView.textContainer?.layoutManager === c.textView.layoutManager) firstResp=\(c.textView.window?.firstResponder === c.textView)"
            }
            if let window = NSApp.keyWindow {
                var all: [NSTextView] = []
                func walk(_ v: NSView) {
                    if let t = v as? NSTextView { all.append(t) }
                    v.subviews.forEach(walk)
                }
                window.contentView.map(walk)
                report += " | inWindow=" + all.map { "\(ObjectIdentifier($0)):\($0.string.count):sel\($0.selectedRange().location)" }.joined(separator: ",")
                report += " | docView=" + String(describing: (window.contentView?.subviews.first?.subviews.compactMap { $0 as? NSScrollView }.first)?.documentView.map { ObjectIdentifier($0) })
            }
            try? report.write(toFile: "/tmp/w1-tv.txt", atomically: true, encoding: .utf8)
        case "winlist":
            var report = ""
            for w in NSApp.windows {
                report += "\(w.title) | vis=\(w.isVisible) | titled=\(w.styleMask.contains(.titled)) | h=\(w.frame.height) | key=\(w.isKeyWindow)\n"
            }
            try? report.write(toFile: "/tmp/w1-wins.txt", atomically: true, encoding: .utf8)
        case "settingshot":
            NSApp.activate(ignoringOtherApps: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                if let submenu = NSApp.mainMenu?.items.first?.submenu,
                   let index = submenu.items.firstIndex(where: { $0.keyEquivalent == "," }) {
                    submenu.performActionForItem(at: index)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                if let window = NSApp.windows.first(where: { $0.isVisible && (($0.identifier?.rawValue.contains("Settings") ?? false) || $0.title.contains("Settings") || $0.title.contains("设置")) }),
                   let view = window.contentView,
                   let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                    view.cacheDisplay(in: view.bounds, to: rep)
                    if let data = rep.representation(using: .png, properties: [:]) {
                        try? data.write(to: URL(fileURLWithPath: "/tmp/w1-settings.png"))
                    }
                }
            }
        case "helpmenu":
            if let help = NSApp.helpMenu, help.items.count > 0 {
                help.performActionForItem(at: 0)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                if let window = NSApp.windows.first(where: { $0.title == NSLocalizedString("w.1 Help", comment: "") }),
                   let view = window.contentView,
                   let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                    view.cacheDisplay(in: view.bounds, to: rep)
                    if let data = rep.representation(using: .png, properties: [:]) {
                        try? data.write(to: URL(fileURLWithPath: "/tmp/w1-help.png"))
                    }
                }
            }
        case "viewmenu":
            NSApp.activate(ignoringOtherApps: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                guard let view = NSApp.mainMenu?.items.first(where: { $0.title == "View" })?.submenu else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    view.cancelTrackingWithoutAnimation()
                }
                view.popUp(positioning: nil, at: NSPoint(x: 100, y: 100), in: NSApp.keyWindow?.contentView)
                execute("menudump")
            }
        case "menudump":
            var report = ""
            for menu in NSApp.mainMenu?.items ?? [] {
                AppDelegate.installMenuCleanup()
                menu.submenu?.update()
                if let sub = menu.submenu { MenuCleanupDelegate.clean(sub) }
                report += "== \(menu.title) ==\n"
                for item in menu.submenu?.items ?? [] {
                    let key = item.keyEquivalent.isEmpty ? "" : " [\(item.keyEquivalentModifierMask.rawValue):\(item.keyEquivalent)]"
                    report += "  \(item.isSeparatorItem ? "---" : item.title)\(key) img=\(item.image != nil)\n"
                }
            }
            try? report.write(toFile: "/tmp/w1-menu.txt", atomically: true, encoding: .utf8)
        case "undo":
            AppState.shared.undoLast()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { dumpWindow() }
        case "trash":
            if let page = AppState.shared.pages.first(where: { $0.url == AppState.shared.session.document.fileURL }) {
                AppState.shared.deletePage(page)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { dumpWindow() }
        case let command where command.hasPrefix("trashdiag"):
            let path = command.dropFirst("trashdiag".count).trimmingCharacters(in: .whitespaces)
            let url = path.isEmpty ? AppState.shared.session.document.fileURL : URL(fileURLWithPath: path)
            try? "pending \(url.path)".write(toFile: "/tmp/w1-trashdiag.txt", atomically: true, encoding: .utf8)
            NSWorkspace.shared.recycle([url]) { trashed, error in
                MainActor.assumeIsolated {
                    var lines = ["recycle: " + (error.map { "\(($0 as NSError).domain) \(($0 as NSError).code)" } ?? "ok") + " trashed=\(trashed.count)"]
                    do {
                        var resulting: NSURL?
                        try FileManager.default.trashItem(at: url, resultingItemURL: &resulting)
                        lines.append("trashItem: ok \(resulting?.path ?? "")")
                    } catch {
                        lines.append("trashItem: \((error as NSError).domain) \((error as NSError).code)")
                    }
                    let dest = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash/w1diag-\(UUID().uuidString).md")
                    do {
                        try FileManager.default.moveItem(at: url, to: dest)
                        lines.append("move: ok")
                    } catch {
                        lines.append("move: \((error as NSError).domain) \((error as NSError).code)")
                    }
                    try? lines.joined(separator: "\n").write(toFile: "/tmp/w1-trashdiag.txt", atomically: true, encoding: .utf8)
                }
            }
        case let command where command.hasPrefix("trashpath "):
            let url = URL(fileURLWithPath: String(command.dropFirst("trashpath ".count)).trimmingCharacters(in: .whitespaces))
            let content = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
            let page = PageInfo(url: url, date: "", sequence: 0, created: Date(), modified: Date(), title: DocumentTitleResolver.derive(from: content), preview: "", content: content)
            AppState.shared.deletePage(page)
        case let command where command.hasPrefix("openpage "):
            AppState.shared.refreshPages()
            let name = String(command.dropFirst("openpage ".count))
            if let page = AppState.shared.pages.first(where: { $0.url.lastPathComponent == name }) {
                AppState.shared.openPage(page)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { dumpWindow() }
        case "selectstart":
            editorTextView()?.setSelectedRange(NSRange(location: 0, length: 0))
        case "clear":
            if let textView = editorTextView() {
                textView.selectAll(nil)
                textView.deleteBackward(nil)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { dumpWindow() }
        case "find":
            AppState.shared.openFind()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { dumpWindow() }
        case let command where command.hasPrefix("daystart "):
            if let hour = Int(command.dropFirst("daystart ".count)) {
                AppState.shared.setDayStartHour(hour)
            }
        default:
            break
        }
    }

    private static func lineRects() -> (blank: NSRect?, first: NSRect?)? {
        guard let textView = NSApp.keyWindow?.firstResponder as? NSTextView,
              let layoutManager = textView.layoutManager,
              let container = textView.textContainer else { return nil }
        layoutManager.ensureLayout(for: container)
        let text = textView.string as NSString
        var blank: NSRect?
        var first: NSRect?
        layoutManager.enumerateLineFragments(
            forGlyphRange: NSRange(location: 0, length: layoutManager.numberOfGlyphs)
        ) { fragment, _, _, glyphRange, stop in
            let charRange = layoutManager.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)
            if charRange.length == 1 && text.character(at: charRange.location) == 10 && charRange.location > 0 {
                blank = fragment
            }
            if charRange.location == 0 && charRange.length > 1 { first = fragment }
            if blank != nil && first != nil { stop.pointee = true }
        }
        return (blank, first)
    }

    private static func probeHitTesting() {
        guard let textView = NSApp.keyWindow?.firstResponder as? NSTextView,
              let layoutManager = textView.layoutManager,
              let container = textView.textContainer,
              let rects = lineRects(), let f = rects.blank, let first = rects.first else { return }
        let inset = textView.textContainerInset
        var report = "inset=\(inset)\nblankFragment=\(f)\n"
        let points: [(String, NSPoint)] = [
            ("fragmentCenter", NSPoint(x: f.midX, y: f.midY + inset.height)),
            ("emptyLineMidColumn", NSPoint(x: 300, y: f.midY + inset.height)),
            ("firstLineCenter", NSPoint(x: first.midX, y: first.midY + inset.height)),
            ("gapAfterFirst", NSPoint(x: 300, y: first.maxY + 8 + inset.height))
        ]
        for (label, point) in points {
            let insertion = textView.characterIndexForInsertion(at: point)
            let containerPoint = NSPoint(x: point.x, y: point.y - inset.height)
            let glyph = layoutManager.characterIndex(for: containerPoint, in: container, fractionOfDistanceBetweenInsertionPoints: nil)
            report += "\(label): point=\(point) insertion=\(insertion) glyphIndex=\(glyph)\n"
        }
        try? report.write(toFile: "/tmp/w1-probe.txt", atomically: true, encoding: .utf8)
        dumpWindow()
    }

    private static func probeHitTest() {
        guard let textView = NSApp.keyWindow?.firstResponder as? NSTextView,
              let layoutManager = textView.layoutManager,
              let container = textView.textContainer,
              let window = textView.window,
              let content = window.contentView,
              let scroll = textView.enclosingScrollView,
              let rects = lineRects(), let blank = rects.blank, let first = rects.first else { return }
        let maxY = max(0, textView.frame.height + scroll.contentInsets.bottom - scroll.contentView.bounds.height)
        scroll.contentView.scroll(to: NSPoint(x: 0, y: maxY))
        scroll.reflectScrolledClipView(scroll.contentView)
        let inset = textView.textContainerInset
        var report = ""
        let lastRect = layoutManager.boundingRect(
            forGlyphRange: NSRange(
                location: max(0, layoutManager.numberOfGlyphs - 1),
                length: min(1, layoutManager.numberOfGlyphs)
            ),
            in: container
        )
        let points: [(String, NSPoint)] = [
            ("blankCenter", NSPoint(x: 300, y: blank.midY + inset.height)),
            ("gapAfterFirst", NSPoint(x: 300, y: first.maxY + 8 + inset.height)),
            ("firstCenter", NSPoint(x: 140, y: first.midY + inset.height)),
            ("lastLine", NSPoint(x: 200, y: lastRect.midY + inset.height)),
            ("belowDocument", NSPoint(x: 300, y: textView.frame.height + 100))
        ]
        for (label, point) in points {
            let inContent = content.convert(point, from: textView)
            let hit = content.hitTest(inContent)
            let hitClass = hit.map { String(describing: type(of: $0)) } ?? "nil"
            let index = textView.characterIndexForInsertion(at: point)
            report += "\(label): hit=\(hitClass) isTextView=\(hit === textView) insertion=\(index)\n"
        }
        report += "textLength=\(textView.string.count) tvHeight=\(textView.frame.height)\n"
        try? report.write(toFile: "/tmp/w1-probe.txt", atomically: true, encoding: .utf8)
        dumpWindow()
    }

    private static func findTextView(in view: NSView?) -> NSTextView? {
        guard let view else { return nil }
        if let textView = view as? NSTextView { return textView }
        for sub in view.subviews {
            if let found = findTextView(in: sub) { return found }
        }
        return nil
    }

    private static func reportMetrics() {
        guard let textView = editorTextView(),
              let layoutManager = textView.layoutManager,
              let container = textView.textContainer else { return }
        layoutManager.ensureLayout(for: container)
        let config = AppState.shared.configuration
        let songti = NSFont(name: "Songti SC", size: config.fontSize)
        var report = "latinNatural=\(layoutManager.defaultLineHeight(for: config.font))\n"
        if let songti {
            report += "cjkNatural=\(layoutManager.defaultLineHeight(for: songti))\n"
        }
        report += "caretHeight=\(config.caretHeight)\n"
        let text = textView.string as NSString
        var english: NSRect?
        var cjk: NSRect?
        layoutManager.enumerateLineFragments(
            forGlyphRange: NSRange(location: 0, length: layoutManager.numberOfGlyphs)
        ) { fragment, used, _, glyphRange, stop in
            let charRange = layoutManager.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)
            let line = text.substring(with: charRange)
            if english == nil && line.hasPrefix("The Strange") { english = fragment }
            if cjk == nil && line.hasPrefix("这是") { cjk = fragment }
            if english != nil && cjk != nil { stop.pointee = true }
        }
        report += "englishFragment=\(english ?? .zero)\ncjkFragment=\(cjk ?? .zero)\n"
        report += "insets=\(textView.enclosingScrollView?.contentInsets ?? NSEdgeInsetsZero)\n"
        report += "topInset=\(textView.textContainerInset.height)\n"
        try? report.write(toFile: "/tmp/w1-metrics.txt", atomically: true, encoding: .utf8)
        dumpWindow()
    }

    private static func verifyExtend() {
        guard let textView = editorTextView() as? CaretTextView,
              let scroll = textView.enclosingScrollView else { return }
        let maxY = max(0, textView.frame.height + scroll.contentInsets.bottom - scroll.contentView.bounds.height)
        scroll.contentView.scroll(to: NSPoint(x: 0, y: maxY))
        scroll.reflectScrolledClipView(scroll.contentView)
        let point = NSPoint(x: 300, y: textView.frame.height + 100)
        let before = textView.string.count
        let extended = textView.extendDocumentForClick(at: point)
        let index = textView.characterIndexForInsertion(at: point)
        textView.setSelectedRange(NSRange(location: index, length: 0))
        let report = "before=\(before) extended=\(extended) after=\(textView.string.count) caret=\(index)\n"
        try? report.write(toFile: "/tmp/w1-probe.txt", atomically: true, encoding: .utf8)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { dumpWindow() }
    }

    private static func dumpWindow() {
        let state = """
        document: \(AppState.shared.session.document.fileURL.path)
        sidebar: \(AppState.shared.sidebarVisible)
        draft: \(AppState.shared.session.isDraft)
        draftDate: \(AppState.shared.session.draftDate)
        today: \(AppState.shared.todayLogical)
        hour: \(AppState.shared.dayStartHour)
        context: \(AppState.shared.scriptContext)
        sysCJK: \(EditorConfiguration.isCJKSystemLanguage)
        pref: \(Locale.preferredLanguages.first ?? "?")
        trashUndo: \(AppState.shared.trashUndoCount)
        pages: \(AppState.shared.pages.count)
        query: \(AppState.shared.searchQuery)
        cursor: \(AppState.shared.session.cursorLocation)
        textLength: \(AppState.shared.session.text.count)
        fullscreen: \(AppState.shared.isFullscreen)
        topFade: \(AppState.shared.topFadeVisible)
        scrollY: \(AppState.shared.session.scrollY)
        appearance: \(AppState.shared.appearance.rawValue)
        effective: \(NSApp.effectiveAppearance.name.rawValue)
        editorBackground: \(findTextView(in: NSApp.windows.first(where: { $0.isVisible })?.contentView)?.backgroundColor.description ?? "nil")
        trafficAlpha: \(NSApp.keyWindow?.standardWindowButton(.closeButton)?.alphaValue ?? -1)
        """
        try? state.write(toFile: "/tmp/w1-state.txt", atomically: true, encoding: .utf8)
        var frames = ""
        if let window = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil }),
           let content = window.contentView {
            frames += "window=\(window.frame)\ncontent=\(content.frame)\n"
            if let textView = findTextView(in: content), let scroll = textView.enclosingScrollView {
                frames += "scroll=\(scroll.frame)\nclipBounds=\(scroll.contentView.bounds)\ninsets=\(scroll.contentInsets)\ntextView=\(textView.frame)\nscrollAutoresize=\(scroll.autoresizingMask.rawValue)\n"
            }
            func tree(_ view: NSView, _ depth: Int) {
                frames += String(repeating: "  ", count: depth) + "\(type(of: view)) \(view.frame)\n"
                if depth < 3 { for sub in view.subviews { tree(sub, depth + 1) } }
            }
            tree(content, 0)
        }
        try? frames.write(toFile: "/tmp/w1-frames.txt", atomically: true, encoding: .utf8)
        var windows = ""
        for window in NSApp.windows {
            windows += "\(type(of: window)) visible=\(window.isVisible) key=\(window.isKeyWindow) main=\(window.isMainWindow) frame=\(window.frame) responder=\(window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil")\n"
        }
        try? windows.write(toFile: "/tmp/w1-windows.txt", atomically: true, encoding: .utf8)
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil }),
              let view = window.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)
        else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        if let data = rep.representation(using: .png, properties: [:]) {
            try? data.write(to: URL(fileURLWithPath: "/tmp/w1-debug.png"))
        }
    }

    private static func editorTextView() -> NSTextView? {
        guard let window = NSApp.windows.first(where: { $0.isVisible && findTextView(in: $0.contentView) != nil }) else { return nil }
        window.makeKeyAndOrderFront(nil)
        let textView = findTextView(in: window.contentView)
        window.makeFirstResponder(textView)
        return textView
    }

    private static func findBarOpen(_ tv: NSTextView) -> Bool {
        guard let field = findField(in: tv.enclosingScrollView) else { return false }
        return !field.isHidden
    }

    private static func findField(in view: NSView?) -> NSView? {
        guard let view else { return nil }
        if view is NSTextField { return view }
        for sub in view.subviews {
            if let found = findField(in: sub) { return found }
        }
        return nil
    }

    private static func insertSampleText() {
        guard let textView = editorTextView() else { return }
        textView.insertText(
            "The Strange Comfort of Distance\nThere is something strange about looking at Earth from very far away.\n\n这是一段中文测试。Mixed 中英文 input should feel natural.",
            replacementRange: textView.selectedRange()
        )
    }
}
#endif