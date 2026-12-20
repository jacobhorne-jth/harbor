import SwiftUI

#if os(macOS)
import AppKit

public extension View {
    /// Attaches a native AppKit cursor rect without intercepting pointer events or flickering inside ScrollViews.
    func harborCursor(_ cursor: NSCursor) -> some View {
        overlay(HarborCursorOverlay(cursor: cursor))
    }
}

private struct HarborCursorOverlay: NSViewRepresentable {
    let cursor: NSCursor

    func makeNSView(context: Context) -> CursorRectView {
        let view = CursorRectView()
        view.cursor = cursor
        return view
    }

    func updateNSView(_ nsView: CursorRectView, context: Context) {
        if nsView.cursor !== cursor {
            nsView.cursor = cursor
            nsView.window?.invalidateCursorRects(for: nsView)
        }
    }
}

private final class CursorRectView: NSView {
    var cursor: NSCursor = .arrow

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func resetCursorRects() {
        discardCursorRects()
        addCursorRect(bounds, cursor: cursor)
    }
}
#else
public extension View {
    func harborCursor(_ cursor: Any) -> some View { self }
}
#endif
