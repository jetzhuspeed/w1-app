import AppKit

@MainActor
final class EditorCoordinator: NSObject, NSTextViewDelegate {
    static weak var current: EditorCoordinator?
    private let appState: AppState
    private(set) var textView: CaretTextView!
    private(set) var scrollView: NSScrollView!
    var loadedLoadID: UUID?
    private var lastParagraphSignature = -1
    private var appliedColors: EditorColorsKey?
    private var scrollObserver: NSObjectProtocol?
    private var frameObserver: NSObjectProtocol?
    private var geometryObserver: NSObjectProtocol?
    private var windowObserver: NSObjectProtocol?
    private var fullscreenObservers: [NSObjectProtocol] = []
    private var mouseMonitor: Any?

    init(appState: AppState) {
        self.appState = appState
        super.init()
        Self.current = self
    }

    func makeScrollView() -> NSScrollView {
        let textView = CaretTextView()
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isEditable = true
        textView.isSelectable = true
        textView.drawsBackground = true
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(
            width: CGFloat.greatestFiniteMagnitude,
            height: CGFloat.greatestFiniteMagnitude
        )
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(
            width: 0,
            height: CGFloat.greatestFiniteMagnitude
        )
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainerInset = NSSize(width: 0, height: appState.configuration.topInset)
        textView.smartInsertDeleteEnabled = false
        textView.usesFindBar = false

        // w.1 must never intervene in the writer's text.
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticTextCompletionEnabled = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.isAutomaticDataDetectionEnabled = false

        textView.delegate = self

        let scrollView = WritingScrollView()
        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.postsFrameChangedNotifications = true

        self.textView = textView
        self.scrollView = scrollView
        applyContainerGeometry()
        geometryObserver = NotificationCenter.default.addObserver(
            forName: NSView.frameDidChangeNotification,
            object: scrollView.contentView,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.applyContainerGeometry()
            }
        }

        scrollObserver = NotificationCenter.default.addObserver(
            forName: NSView.boundsDidChangeNotification,
            object: scrollView.contentView,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.boundsChanged()
            }
        }

        frameObserver = NotificationCenter.default.addObserver(
            forName: NSView.frameDidChangeNotification,
            object: scrollView,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.updateBottomInset()
            }
        }

        windowObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            MainActor.assumeIsolated {
                guard let self,
                      let window = note.object as? NSWindow,
                      window === self.scrollView.window else { return }
                window.tabbingMode = .disallowed
                self.syncDocumentIfNeeded()
                if let responder = window.firstResponder as? NSView,
                   responder !== self.textView,
                   responder.enclosingScrollView === self.scrollView { return }
                #if DEBUG
                CaretTextView.caretLog.append("didBecomeKey->tv")
                #endif
                window.makeFirstResponder(self.textView)
            }
        }

        for name in [NSWindow.didEnterFullScreenNotification, NSWindow.didExitFullScreenNotification] {
            fullscreenObservers.append(NotificationCenter.default.addObserver(
                forName: name,
                object: nil,
                queue: .main
            ) { [weak self] note in
                MainActor.assumeIsolated {
                    guard let self,
                          let window = note.object as? NSWindow,
                          window === self.scrollView.window else { return }
                    self.appState.isFullscreen = window.styleMask.contains(.fullScreen)
                    self.updateBottomInset()
                    self.typewriterScrollIfNeeded()
                    self.refreshTopFade()
                }
            })
        }

        mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] event in
            MainActor.assumeIsolated {
                self?.setTrafficLights(hidden: false)
                self?.updateFindBarCursor(for: event)
            }
            return event
        }

        DispatchQueue.main.async { [weak self] in
            guard let self, let window = self.scrollView.window else { return }
            window.tabbingMode = .disallowed
            window.setFrameAutosaveName("W1MainWindow")
            window.makeFirstResponder(self.textView)
            self.updateBottomInset()
            self.syncDocumentIfNeeded()
        }

        return scrollView
    }

    /// The editor spans the whole window so any click lands in the text
    /// view; the container is centered and padded so the caret at a full
    /// line's end is not clipped by the container edge.
    func applyContainerGeometry() {
        guard let textView, let scrollView else { return }
        let config = appState.configuration
        let width = scrollView.contentView.bounds.width
        guard width > 0 else { return }
        let column = EditorConfiguration.columnWidth(
            in: width, context: appState.scriptContext, fontSize: config.fontSize
        )
        let overflow = config.caretOverflow
        textView.textContainer?.lineFragmentPadding = overflow
        textView.textContainerInset = NSSize(
            width: max(0, (width - column) / 2 - overflow),
            height: config.topInset
        )
    }

    func applyAppearance(colors: EditorColors, configuration: EditorConfiguration) {
        let key = EditorColorsKey(colors: colors, fontSize: configuration.fontSize, lineSpacing: configuration.lineSpacing, context: appState.scriptContext)
        guard key != appliedColors else { return }
        appliedColors = key

        textView.backgroundColor = colors.background
        textView.caretColor = colors.insertionPoint
        textView.caretWidth = configuration.cursorWidth
        textView.selectedTextAttributes = [.backgroundColor: colors.selection]
        scrollView.backgroundColor = colors.background

        let context = appState.scriptContext
        let attributes = configuration.typingAttributes(colors: colors, context: context)
        textView.typingAttributes = attributes
        textView.defaultParagraphStyle = configuration.paragraphStyle(for: context)
        if let storage = textView.textStorage, storage.length > 0 {
            storage.setAttributes(attributes, range: NSRange(location: 0, length: storage.length))
        }
        lastParagraphSignature = -1
        applyParagraphStyles()
        applyContainerGeometry()
        if appState.findVisible {
            appState.refreshFindMatches()
        }
    }

    func refreshBottomInset() {
        updateBottomInset()
    }

    private func updateBottomInset() {
        let clipHeight = scrollView.contentView.bounds.height
        let config = appState.configuration
        if let scroll = scrollView as? WritingScrollView {
            scroll.desiredBottomInset = max(0, clipHeight * config.bottomWhitespaceFraction - config.topInset)
            scroll.contentInsets = scroll.contentInsets
        }
    }

    /// Per-paragraph typography: quote lines ("> ") center with 1.5x line
    /// height breathing room; everything else uses the page's script context.
    private func applyParagraphStyles() {
        guard let storage = textView.textStorage else { return }
        let ns = textView.string as NSString
        let full = NSRange(location: 0, length: ns.length)
        var newlines = 0
        var quotes = 0
        ns.enumerateSubstrings(in: full, options: .byParagraphs) { sub, range, _, _ in
            newlines += 1
            if let sub, sub.hasPrefix("> ") { quotes += 1 }
        }
        let signature = newlines * 31 + quotes
        guard signature != lastParagraphSignature else { return }
        lastParagraphSignature = signature
        let context = appState.scriptContext
        storage.addAttribute(.paragraphStyle, value: appState.configuration.paragraphStyle(for: context), range: full)
        ns.enumerateSubstrings(in: full, options: .byParagraphs) { sub, range, _, _ in
            guard let sub else { return }
            if sub.hasPrefix("> ") {
                storage.addAttribute(.paragraphStyle, value: self.appState.configuration.paragraphStyle(for: context, quote: true), range: range)
            } else if ScriptContext.isRTL(sub) {
                let rtl = NSMutableParagraphStyle()
                rtl.lineSpacing = self.appState.configuration.lineSpacing
                rtl.paragraphSpacing = context.paragraphSpacing(self.appState.configuration.fontSize, lineSpacing: self.appState.configuration.lineSpacing)
                rtl.lineBreakStrategy = .pushOut
                rtl.alignment = .natural
                storage.addAttribute(.paragraphStyle, value: rtl, range: range)
            }
        }
        let docLanguage = ScriptContext.documentLanguage(textView.string)
        for run in ScriptContext.languageRuns(for: textView.string) {
            storage.addAttribute(ScriptContext.languageKey, value: run.language, range: run.range)
            storage.addAttribute(.font, value: appState.configuration.font(for: run.language), range: run.range)
        }
        textView.typingAttributes[ScriptContext.languageKey] = docLanguage
        textView.typingAttributes[.font] = appState.configuration.font(for: docLanguage)
    }

    /// New characters must join the script of the run they land in: a
    /// document-level typing font renders Latin in Songti (smaller glyphs)
    /// on any page that also contains han, and vice versa.
    private func refreshRunFontsAroundCaret() {
        guard let textView, let storage = textView.textStorage else { return }
        let ns = textView.string as NSString
        guard ns.length > 0 else { return }
        let loc = min(textView.selectedRange().location, ns.length)
        let para = ns.paragraphRange(for: NSRange(location: loc, length: 0))
        let sub = ns.substring(with: para)
        for run in ScriptContext.languageRuns(for: sub) {
            let range = NSRange(location: para.location + run.range.location, length: run.range.length)
            storage.addAttribute(ScriptContext.languageKey, value: run.language, range: range)
            storage.addAttribute(.font, value: appState.configuration.font(for: run.language), range: range)
        }
    }

    private func syncTypingAttributesToCaret() {
        guard let textView, let storage = textView.textStorage else { return }
        let ns = textView.string as NSString
        guard ns.length > 0 else { return }
        let at = min(max(0, textView.selectedRange().location - 1), ns.length - 1)
        if let font = storage.attribute(.font, at: at, effectiveRange: nil) as? NSFont {
            textView.typingAttributes[.font] = font
        }
        if let language = storage.attribute(ScriptContext.languageKey, at: at, effectiveRange: nil) as? String {
            textView.typingAttributes[ScriptContext.languageKey] = language
        }
    }

    private var findFocusTimer: Timer?

    /// SwiftUI/AppKit can silently drop the find field's firstResponder
    /// (overlay install, value sync). Heal it unless the writer has recently
    /// clicked or typed in the body on purpose.
    func startFindFocusGuard() {
        stopFindFocusGuard()
        findFocusTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.appState.findVisible,
                      let window = self.textView.window else { return }
                if let content = window.contentView {
                    window.invalidateCursorRects(for: content)
                }
                guard window.firstResponder === self.textView,
                      Date().timeIntervalSince(self.textView.lastBodyInput) > 0.6,
                      let field = self.findFieldInWindow() else { return }
                window.makeFirstResponder(field)
            }
        }
    }

    func stopFindFocusGuard() {
        findFocusTimer?.invalidate()
        findFocusTimer = nil
    }

    private func findFieldInWindow() -> NSTextField? {
        func walk(_ v: NSView) -> NSTextField? {
            if let f = v as? NSTextField { return f }
            for s in v.subviews { if let found = walk(s) { return found } }
            return nil
        }
        return textView.window?.contentView.flatMap(walk)
    }

    func applyFindHighlights(matches: [NSRange], current: NSRange?, colors: EditorColors) {
        guard let lm = textView.layoutManager else { return }
        let full = NSRange(location: 0, length: (textView.string as NSString).length)
        lm.removeTemporaryAttribute(.backgroundColor, forCharacterRange: full)
        let weaker = colors.selection.withAlphaComponent(0.45)
        for range in matches where range != current {
            lm.addTemporaryAttribute(.backgroundColor, value: weaker, forCharacterRange: range)
        }
        if let current {
            lm.addTemporaryAttribute(.backgroundColor, value: colors.selection, forCharacterRange: current)
        }
    }

    /// Cursor rects registered by dynamically installed SwiftUI-hosted AppKit
    /// views are unreliable; set the cursor explicitly after the window's own
    /// cursor update has run (next runloop turn).
    private func updateFindBarCursor(for event: NSEvent) {
        guard appState.findVisible,
              let window = textView.window,
              let content = window.contentView else { return }
        let point = event.locationInWindow
        guard var view = content.hitTest(point) else { return }
        var cursor: NSCursor?
        while true {
            let name = String(describing: type(of: view))
            if name.contains("HandCursorButton") { cursor = .pointingHand; break }
            if name.contains("IBeamCursorTextField") { cursor = .iBeam; break }
            if name.contains("ShieldView") { cursor = .arrow; break }
            if let next = view.superview { view = next } else { break }
        }
        if cursor == nil {
            let barInWindow = NSRect(x: 0, y: window.frame.height - 62, width: window.frame.width, height: 36)
            if barInWindow.contains(point) { cursor = .arrow }
        }
        if let cursor {
            DispatchQueue.main.async { cursor.set() }
        }
    }

    func invalidateFindCursorRects() {
        textView.window?.invalidateCursorRects(for: textView)
    }

    func clearFindHighlights() {
        guard let lm = textView.layoutManager else { return }
        lm.removeTemporaryAttribute(.backgroundColor, forCharacterRange: NSRange(location: 0, length: (textView.string as NSString).length))
    }

    func scrollToRange(_ range: NSRange) {
        textView.scrollRangeToVisible(range)
    }

    func restoreScroll(_ y: CGFloat) {
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: y))
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    func focusEditor() {
        guard let window = textView.window,
              window.firstResponder !== textView else { return }
        // While the find bar is open, focus belongs to the writer's search;
        // document clicks still take focus natively through mouseDown.
        if appState.findVisible { return }
        #if DEBUG
        CaretTextView.caretLog.append("focusEditor->tv")
        #endif
        window.makeFirstResponder(textView)
    }

    func syncDocumentIfNeeded() {
        let session = appState.session
        guard loadedLoadID != session.loadID else { return }
        loadedLoadID = session.loadID

        textView.undoManager?.removeAllActions()
        textView.string = session.text
        lastParagraphSignature = -1
        applyParagraphStyles()

        if let container = textView.textContainer {
            textView.layoutManager?.ensureLayout(for: container)
        }

        let length = (textView.string as NSString).length
        let cursor = min(session.restoreCursor ?? 0, length)
        textView.setSelectedRange(NSRange(location: cursor, length: 0))

        if let scrollY = session.restoreScroll, scrollY > 0 {
            scrollView.contentView.scroll(to: NSPoint(x: 0, y: scrollY))
            scrollView.reflectScrolledClipView(scrollView.contentView)
        } else if session.restoreCursor != nil {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if let container = self.textView.textContainer {
                    self.textView.layoutManager?.ensureLayout(for: container)
                }
                self.textView.scrollRangeToVisible(self.textView.selectedRange())
            }
        }
        session.consumeRestoreState()

        textView.window?.makeFirstResponder(textView)
    }

    // MARK: - NSTextViewDelegate

    func textDidChange(_ notification: Notification) {
        appState.noteKeystroke()
        appState.session.updateText(textView.string)
        appState.updateScriptContext()
        appState.refreshFindMatches()
        refreshRunFontsAroundCaret()
        syncTypingAttributesToCaret()
        appState.autosave.textDidChange()
        setTrafficLights(hidden: true)
        NSCursor.setHiddenUntilMouseMoves(true)
        typewriterScrollIfNeeded()
    }

    /// Chinese IME convention: single typed ASCII punctuation becomes its
    /// fullwidth form in CJK context. Pasted text is never altered.
    static let fullwidthPunctuation: [String: String] = [
        ",": "，", ".": "。", "?": "？", "!": "！", ";": "；", ":": "：",
        "(": "（", ")": "）"
    ]

    func textView(_ textView: NSTextView, shouldChangeTextIn affectedCharRange: NSRange, replacementString: String?) -> Bool {
        guard (textView as? CaretTextView)?.isPastingVerbatim != true,
              let replacement = replacementString,
              replacement.count == 1,
              let mapped = Self.fullwidthPunctuation[replacement],
              ScriptContext.wantsFullwidthPunctuation(in: textView.string as NSString, at: affectedCharRange.location)
        else { return true }
        textView.insertText(mapped, replacementRange: affectedCharRange)
        return false
    }

    func undoManager(for textView: NSTextView) -> UndoManager? {
        appState.textUndoManager
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        appState.session.cursorLocation = textView.selectedRange().location
        syncTypingAttributesToCaret()
        // Caret placement (mouse or keys) stays static like windowed mode;
        // only typing drives the fullscreen typewriter scroll.
    }

    // MARK: - Window chrome

    private func setTrafficLights(hidden: Bool) {
        guard let window = textView.window,
              !window.styleMask.contains(.fullScreen) else { return }
        let buttons: [NSButton?] = [
            window.standardWindowButton(.closeButton),
            window.standardWindowButton(.miniaturizeButton),
            window.standardWindowButton(.zoomButton)
        ]
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            for button in buttons.compactMap({ $0 }) {
                button.animator().alphaValue = hidden ? 0 : 1
            }
        }
    }

    // MARK: - Scrolling

    private func boundsChanged() {
        let y = scrollView.contentView.bounds.origin.y
        appState.session.scrollY = y
        refreshTopFade()
        if appState.findVisible {
            invalidateFindCursorRects()
        }
    }

    private func refreshTopFade() {
        appState.topFadeVisible = appState.isFullscreen && scrollView.contentView.bounds.origin.y > 1
    }

    private func typewriterScrollIfNeeded(force: Bool = false) {
        guard force || appState.isFullscreen else { return }
        let clipHeight = scrollView.contentView.bounds.height
        guard clipHeight > 0 else { return }
        if let container = textView.textContainer {
            textView.layoutManager?.ensureLayout(for: container)
        }
        let range = textView.selectedRange()
        guard let layoutManager = textView.layoutManager,
              let container = textView.textContainer else { return }
        let glyphRange = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        let caretRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: container)
        let caretY = caretRect.minY + textView.textContainerInset.height
        let target = caretY - clipHeight * appState.configuration.fullscreenCaretFraction
        let maxY = max(0, textView.frame.height + scrollView.contentInsets.bottom - clipHeight)
        let clamped = min(max(0, target), maxY)
        if abs(scrollView.contentView.bounds.origin.y - clamped) > 1 {
            scrollView.contentView.scroll(to: NSPoint(x: 0, y: clamped))
            scrollView.reflectScrolledClipView(scrollView.contentView)
        }
    }
}

private struct EditorColorsKey: Equatable {
    let background: String
    let text: String
    let fontSize: CGFloat
    let lineSpacing: CGFloat
    let context: ScriptContext

    init(colors: EditorColors, fontSize: CGFloat, lineSpacing: CGFloat, context: ScriptContext) {
        self.background = colors.background.description
        self.text = colors.text.description
        self.fontSize = fontSize
        self.lineSpacing = lineSpacing
        self.context = context
    }
}