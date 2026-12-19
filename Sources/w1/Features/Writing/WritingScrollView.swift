import AppKit

final class WritingScrollView: NSScrollView {
    // AppKit zeroes contentInsets during tiling after resizes; re-assert the
    // desired bottom inset after every tile so the paper margin stays stable.
    var desiredBottomInset: CGFloat = 0

    override func tile() {
        super.tile()
        if contentInsets.bottom != desiredBottomInset {
            contentInsets.bottom = desiredBottomInset
        }
    }

    // NSScrollView.hitTest swallows clicks when contentInsets are non-zero
    // (the half-window bottom whitespace), and NSClipView.hitTest also
    // returns nil for the last line and the area below the document.
    // Route every in-clip click to the document view; NSTextView maps
    // points below the text to the document end, like TextEdit does.
    // Find-bar clicks are redirected back to the bar in CaretTextView.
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