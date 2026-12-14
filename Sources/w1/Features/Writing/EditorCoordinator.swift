import AppKit

@MainActor
final class EditorCoordinator: NSObject, NSTextViewDelegate {
    private let appState: AppState
    private(set) var textView: NSTextView!
    private(set) var scrollView: NSScrollView!
    private var loadedLoadID: UUID?
    private var appliedColors: EditorColorsKey?
    private var scrollObserver: NSObjectProtocol?
    private var windowObserver: NSObjectProtocol?

    init(appState: AppState) {
        self.appState = appState
    }

    func makeScrollView() -> NSScrollView {
        let textView = NSTextView()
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
        textView.textContainerInset = NSSize(width: 0, height: appState.configuration.topInset)
        textView.smartInsertDeleteEnabled = false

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

        let scrollView = NSScrollView()
        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true

        self.textView = textView
        self.scrollView = scrollView

        scrollView.contentView.postsBoundsChangedNotifications = true
        scrollObserver = NotificationCenter.default.addObserver(
            forName: NSView.boundsDidChangeNotification,
            object: scrollView.contentView,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.appState.session.scrollY = self.scrollView.contentView.bounds.origin.y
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
                self.syncDocumentIfNeeded()
                window.makeFirstResponder(self.textView)
            }
        }

        DispatchQueue.main.async { [weak self] in
            guard let self, let window = self.scrollView.window else { return }
            window.setFrameAutosaveName("W1MainWindow")
            window.makeFirstResponder(self.textView)
            self.syncDocumentIfNeeded()
        }

        return scrollView
    }

    func applyAppearance(colors: EditorColors, configuration: EditorConfiguration) {
        let key = EditorColorsKey(colors: colors, fontSize: configuration.fontSize)
        guard key != appliedColors else { return }
        appliedColors = key

        textView.backgroundColor = colors.background
        textView.insertionPointColor = colors.insertionPoint
        textView.selectedTextAttributes = [.backgroundColor: colors.selection]
        scrollView.backgroundColor = colors.background

        let attributes = configuration.typingAttributes(colors: colors)
        textView.typingAttributes = attributes
        textView.defaultParagraphStyle = configuration.paragraphStyle
        if let storage = textView.textStorage, storage.length > 0 {
            storage.setAttributes(attributes, range: NSRange(location: 0, length: storage.length))
        }
        textView.textContainerInset = NSSize(width: 0, height: configuration.topInset)
    }

    func focusEditor() {
        guard let window = textView.window,
              window.firstResponder !== textView else { return }
        window.makeFirstResponder(textView)
    }

    func syncDocumentIfNeeded() {
        let session = appState.session
        guard loadedLoadID != session.loadID else { return }
        loadedLoadID = session.loadID

        textView.undoManager?.removeAllActions()
        textView.string = session.text

        if let container = textView.textContainer {
            textView.layoutManager?.ensureLayout(for: container)
        }

        let length = (textView.string as NSString).length
        let cursor = min(session.restoreCursor ?? 0, length)
        textView.setSelectedRange(NSRange(location: cursor, length: 0))

        if let scrollY = session.restoreScroll, scrollY > 0 {
            scrollView.contentView.scroll(to: NSPoint(x: 0, y: scrollY))
            scrollView.reflectScrolledClipView(scrollView.contentView)
        }
        session.consumeRestoreState()

        textView.window?.makeFirstResponder(textView)
    }

    // MARK: - NSTextViewDelegate

    func textDidChange(_ notification: Notification) {
        appState.session.updateText(textView.string)
        appState.autosave.textDidChange()
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        appState.session.cursorLocation = textView.selectedRange().location
    }
}

private struct EditorColorsKey: Equatable {
    let background: String
    let text: String
    let fontSize: CGFloat

    init(colors: EditorColors, fontSize: CGFloat) {
        self.background = colors.background.description
        self.text = colors.text.description
        self.fontSize = fontSize
    }
}