import SwiftUI

#if os(macOS)
import AppKit

public extension View {
    /// Applies a native macOS cursor that stays rock-solid inside ScrollViews, overlays, and active drags.
    /// Uses WindowServer-backed `.pointerStyle` on macOS 15+ and an NSTrackingArea cursor rect on macOS 14.
    @ViewBuilder
    func harborCursor(_ cursor: NSCursor) -> some View {
        if #available(macOS 15.0, *) {
            self.pointerStyle(cursor.harborPointerStyle)
        } else {
            self.overlay(HarborCursorOverlay(cursor: cursor))
        }
    }

    @ViewBuilder
    func harborResizeCursor(top: Bool) -> some View {
        if #available(macOS 15.0, *) {
            self.pointerStyle(.frameResize(position: top ? .top : .bottom, directions: .all))
        } else {
            self.overlay(HarborCursorOverlay(cursor: .resizeUpDown))
        }
    }
}

@available(macOS 15.0, *)
private extension NSCursor {
    var harborPointerStyle: PointerStyle {
        if self === NSCursor.pointingHand { return .link }
        if self === NSCursor.openHand { return .grabIdle }
        if self === NSCursor.closedHand { return .grabActive }
        if self === NSCursor.resizeUpDown { return .frameResize(position: .bottom, directions: .all) }
        if self === NSCursor.resizeLeftRight { return .columnResize }
        if self === NSCursor.iBeam { return .horizontalText }
        return .default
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
    private var trackingArea: NSTrackingArea?

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.cursorUpdate, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func cursorUpdate(with event: NSEvent) {
        cursor.set()
    }

    override func resetCursorRects() {
        discardCursorRects()
        addCursorRect(bounds, cursor: cursor)
    }
}
#else
public extension View {
    func harborCursor(_ cursor: Any) -> some View { self }
    func harborResizeCursor(top: Bool) -> some View { self }
}
#endif
