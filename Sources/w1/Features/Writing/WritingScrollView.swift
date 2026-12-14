import AppKit

final class WritingScrollView: NSScrollView {
    // NSScrollView.hitTest swallows clicks when contentInsets are non-zero
    // (the half-window bottom whitespace), and NSClipView.hitTest also
    // returns nil for the last line and the area below the document.
    // Route every in-clip click to the document view; NSTextView maps
    // points below the text to the document end, like TextEdit does.
    override func hitTest(_ point: NSPoint) -> NSView? {
        if let scroller = verticalScroller,
           !scroller.isHidden,
           scroller.alphaValue > 0.01,
           scroller.frame.contains(point) {
            return scroller.hitTest(convert(point, to: scroller))
        }
        let inClip = contentView.convert(point, from: self)
        if contentView.bounds.contains(inClip), let document = contentView.documentView {
            return document
        }
        return super.hitTest(point)
    }
}