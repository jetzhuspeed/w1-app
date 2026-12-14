import AppKit

final class WritingScrollView: NSScrollView {
    // NSScrollView.hitTest swallows clicks when contentInsets are non-zero
    // (the half-window bottom whitespace). Route hits through the clip view
    // ourselves, keeping scroller interaction intact.
    override func hitTest(_ point: NSPoint) -> NSView? {
        if let scroller = verticalScroller,
           !scroller.isHidden,
           scroller.alphaValue > 0.01,
           scroller.frame.contains(point) {
            return scroller.hitTest(convert(point, to: scroller))
        }
        let inClip = contentView.convert(point, from: self)
        if contentView.bounds.contains(inClip), let hit = contentView.hitTest(inClip) {
            return hit
        }
        return super.hitTest(point)
    }
}