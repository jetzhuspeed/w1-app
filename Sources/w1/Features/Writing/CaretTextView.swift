import AppKit

final class CaretTextView: NSTextView {
    var caretWidth: CGFloat = 2
    var caretColor: NSColor = .textColor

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