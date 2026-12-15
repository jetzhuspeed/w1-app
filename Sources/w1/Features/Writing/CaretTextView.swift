import AppKit

final class CaretTextView: NSTextView {
    var caretWidth: CGFloat = 2
    var caretColor: NSColor = .textColor
    private(set) var lastCaretRect: NSRect = .zero
    private(set) var isPastingVerbatim = false

    override func paste(_ sender: Any?) {
        isPastingVerbatim = true
        super.paste(sender)
        isPastingVerbatim = false
    }

    override func pasteAsPlainText(_ sender: Any?) {
        isPastingVerbatim = true
        super.pasteAsPlainText(sender)
        isPastingVerbatim = false
    }

    override func pasteAsRichText(_ sender: Any?) {
        isPastingVerbatim = true
        super.pasteAsRichText(sender)
        isPastingVerbatim = false
    }
    #if DEBUG
    static var caretLog: [String] = []
    private func clog(_ msg: String) {
        Self.caretLog.append(msg)
        if Self.caretLog.count > 400 { Self.caretLog.removeFirst(Self.caretLog.count - 400) }
    }
    #endif

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if redirectFindBarClick(event, at: point) { return }
        if event.clickCount == 1,
           event.modifierFlags.intersection([.shift, .command, .option, .control]).isEmpty {
            extendDocumentForClick(at: point)
        }
        #if DEBUG
        clog("down enter loc=\(selectedRange().location) aff=\(selectionAffinity.rawValue)")
        #endif
        super.mouseDown(with: event)
        #if DEBUG
        clog("down after super loc=\(selectedRange().location) aff=\(selectionAffinity.rawValue)")
        #endif
        applyTrailingClickAffinity(at: point)
        #if DEBUG
        clog("down after affinity loc=\(selectedRange().location) aff=\(selectionAffinity.rawValue)")
        #endif
    }

    #if DEBUG
    override func mouseUp(with event: NSEvent) {
        clog("up enter loc=\(selectedRange().location) aff=\(selectionAffinity.rawValue)")
        super.mouseUp(with: event)
        clog("up after super loc=\(selectedRange().location) aff=\(selectionAffinity.rawValue)")
    }
    #endif

    // A soft-wrapped line has no distinct "end" position: the index after
    // its last glyph is also the next line's start, so a trailing click
    // shows the caret on the next line. Use upstream affinity when the
    // click lands right of the previous line's last glyph.
    private func applyTrailingClickAffinity(at point: NSPoint) {
        guard let lm = layoutManager else { return }
        let idx = selectedRange().location
        let ns = string as NSString
        guard idx > 0, idx < ns.length, ns.character(at: idx - 1) != 10 else { return }
        let glyphIdx = lm.glyphIndexForCharacter(at: idx)
        var fragRange = NSRange()
        lm.lineFragmentRect(forGlyphAt: glyphIdx, effectiveRange: &fragRange)
        let fragChars = lm.characterRange(forGlyphRange: fragRange, actualGlyphRange: nil)
        guard fragChars.location == idx else { return }
        let prevGlyph = lm.glyphIndexForCharacter(at: idx - 1)
        var prevRange = NSRange()
        let prevRect = lm.lineFragmentRect(forGlyphAt: prevGlyph, effectiveRange: &prevRange)
        let containerPoint = NSPoint(x: point.x - textContainerInset.width,
                                     y: point.y - textContainerInset.height)
        // characterIndexForInsertion already resolves clicks past the last
        // glyph's midpoint to the wrap boundary; the y check keeps clicks
        // aimed at the next line's start downstream.
        if containerPoint.y >= prevRect.minY, containerPoint.y < prevRect.maxY {
            setSelectedRange(selectedRange(), affinity: .upstream, stillSelecting: false)
            #if DEBUG
            clog("affinity set upstream loc=\(idx)")
            #endif
        }
    }

    /// The scroll view routes bar-area clicks to the text view; hand them
    /// back to the find bar so its field and buttons stay usable.
    private func redirectFindBarClick(_ event: NSEvent, at point: NSPoint) -> Bool {
        guard let scroll = enclosingScrollView,
              let bar = scroll.subviews.first(where: { String(describing: type(of: $0)).contains("TextFinderBar") }),
              !bar.isHidden else { return false }
        let inBar = bar.convert(point, from: self)
        guard bar.bounds.contains(inBar) else { return false }
        if let control = Self.firstControl(in: bar, containing: inBar) {
            control.mouseDown(with: event)
            return true
        }
        if let field = Self.firstTextField(in: bar) {
            window?.makeFirstResponder(field)
        }
        return true
    }

    private static func firstControl(in view: NSView, containing point: NSPoint) -> NSControl? {
        if let control = view as? NSControl, !(view is NSTextField), !view.isHidden,
           view.bounds.contains(point) {
            return control
        }
        for sub in view.subviews {
            let local = sub.convert(point, from: view)
            if let found = firstControl(in: sub, containing: local) { return found }
        }
        return nil
    }

    private static func firstTextField(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField { return field }
        for sub in view.subviews {
            if let found = firstTextField(in: sub) { return found }
        }
        return nil
    }

    // Clicking the paper whitespace below the last line grows the document
    // with empty paragraphs so the caret can land where the writer clicked.
    @discardableResult
    func extendDocumentForClick(at point: NSPoint) -> Bool {
        guard let layoutManager, let textContainer else { return false }
        layoutManager.ensureLayout(for: textContainer)
        let containerY = point.y - textContainerInset.height
        let usedHeight = layoutManager.usedRect(for: textContainer).height
        guard containerY > usedHeight else { return false }

        let lineHeight = (typingAttributes[.paragraphStyle] as? NSParagraphStyle)?
            .maximumLineHeight ?? layoutManager.defaultLineHeight(for: font ?? NSFont.systemFont(ofSize: 19))
        guard lineHeight > 0 else { return false }
        let lineIndex = Int((containerY - usedHeight) / lineHeight)
        let ns = string as NSString
        var insertion = ""
        var base = ns.length
        if ns.length > 0 && ns.character(at: ns.length - 1) != 10 {
            insertion += "\n"
            base += 1
        }
        insertion += String(repeating: "\n", count: lineIndex + 1)
        insertText(insertion, replacementRange: NSRange(location: ns.length, length: 0))
        setSelectedRange(NSRange(location: base + lineIndex, length: 0))
        return true
    }

    override func drawInsertionPoint(in rect: NSRect, color: NSColor, turnedOn: Bool) {
        // Tight typographic box: cap top to descender bottom. The native
        // ascender-to-descender box floats visibly above capital letters.
        let ns = string as NSString
        // Empty storage has no attributes to query; asking raises NSRangeException.
        let runFont: NSFont
        if ns.length > 0 {
            let at = min(selectedRange().location, ns.length - 1)
            runFont = (textStorage?.attribute(.font, at: at, effectiveRange: nil) as? NSFont)
                ?? font ?? NSFont.systemFont(ofSize: 19)
        } else {
            runFont = (typingAttributes[.font] as? NSFont)
                ?? font ?? NSFont.systemFont(ofSize: 19)
        }
        let baseline = rect.origin.y + runFont.ascender
        let caretRect = NSRect(
            x: rect.origin.x,
            y: baseline - runFont.capHeight,
            width: caretWidth,
            height: runFont.capHeight + abs(runFont.descender)
        )
        if turnedOn { lastCaretRect = caretRect }
        #if DEBUG
        clog("draw rect=\(rect) on=\(turnedOn)")
        #endif
        if turnedOn {
            caretColor.setFill()
        } else {
            backgroundColor.setFill()
        }
        caretRect.fill()
    }

    // AppKit invalidates caret moves with a 1pt-wide rect; without widening
    // it, the extra column of our 2pt caret survives as a ghost caret.
    override func setNeedsDisplay(_ invalidRect: NSRect) {
        super.setNeedsDisplay(invalidRect.insetBy(dx: -caretWidth, dy: 0))
    }
}