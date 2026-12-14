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
}