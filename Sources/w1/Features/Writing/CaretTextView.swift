import AppKit

final class CaretTextView: NSTextView {
    var caretWidth: CGFloat = 2
    var caretColor: NSColor = .textColor

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if event.clickCount == 1,
           event.modifierFlags.intersection([.shift, .command, .option, .control]).isEmpty {
            extendDocumentForClick(at: point)
        }
        super.mouseDown(with: event)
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
        let caretRect = NSRect(x: rect.origin.x, y: rect.origin.y, width: caretWidth, height: rect.height)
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