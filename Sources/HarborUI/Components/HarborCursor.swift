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

    @ViewBuilder
    func harborMoveCursor() -> some View {
        if #available(macOS 15.0, *) {
            self.pointerStyle(HarborCursors.movePointerStyle)
        } else {
            self.overlay(HarborCursorOverlay(cursor: HarborCursors.moveCursor))
        }
    }

    /// Shows the clicking pointer on hover and switches to the 4-arrow move cursor while dragging.
    @ViewBuilder
    func harborDraggableCursor(isDragging: Bool) -> some View {
        if isDragging {
            self.harborMoveCursor()
        } else {
            self.harborCursor(.pointingHand)
        }
    }
}

public struct EventBodyCursorModifier: ViewModifier {
    public let isDragging: Bool
    public init(isDragging: Bool) {
        self.isDragging = isDragging
    }
    public func body(content: Content) -> some View {
        content.harborDraggableCursor(isDragging: isDragging)
    }
}

public struct OptionalMoveCursorModifier: ViewModifier {
    public let active: Bool
    public init(active: Bool) {
        self.active = active
    }
    @ViewBuilder
    public func body(content: Content) -> some View {
        if active {
            content.harborMoveCursor()
        } else {
            content
        }
    }
}

@MainActor
public enum HarborCursors {
    public static let moveCursor: NSCursor = {
        let img = makeFourArrowMoveImage(size: 20)
        return NSCursor(image: img, hotSpot: NSPoint(x: 10, y: 10))
    }()

    @available(macOS 15.0, *)
    public static let movePointerStyle: PointerStyle = {
        let img = makeFourArrowMoveImage(size: 20)
        return .image(Image(nsImage: img), hotSpot: .center)
    }()

    /// Draws a crisp macOS-style 4-arrow move cursor (black fill with white outline).
    private static func makeFourArrowMoveImage(size: CGFloat) -> NSImage {
        let img = NSImage(size: NSSize(width: size, height: size))
        img.lockFocus()
        defer { img.unlockFocus() }

        let c = size / 2
        let arm: CGFloat = 6.8
        let head: CGFloat = 3.0
        let shaft: CGFloat = 1.05

        let path = NSBezierPath()
        // Top arrow
        path.move(to: NSPoint(x: c, y: c + arm + 1.4))
        path.line(to: NSPoint(x: c - head, y: c + arm - 1.8))
        path.line(to: NSPoint(x: c - shaft, y: c + arm - 1.8))
        path.line(to: NSPoint(x: c - shaft, y: c + shaft))
        // Left arrow
        path.line(to: NSPoint(x: c - arm + 1.8, y: c + shaft))
        path.line(to: NSPoint(x: c - arm + 1.8, y: c + head))
        path.line(to: NSPoint(x: c - arm - 1.4, y: c))
        path.line(to: NSPoint(x: c - arm + 1.8, y: c - head))
        path.line(to: NSPoint(x: c - arm + 1.8, y: c - shaft))
        path.line(to: NSPoint(x: c - shaft, y: c - shaft))
        // Bottom arrow
        path.line(to: NSPoint(x: c - shaft, y: c - arm + 1.8))
        path.line(to: NSPoint(x: c - head, y: c - arm + 1.8))
        path.line(to: NSPoint(x: c, y: c - arm - 1.4))
        path.line(to: NSPoint(x: c + head, y: c - arm + 1.8))
        path.line(to: NSPoint(x: c + shaft, y: c - arm + 1.8))
        path.line(to: NSPoint(x: c + shaft, y: c - shaft))
        // Right arrow
        path.line(to: NSPoint(x: c + arm - 1.8, y: c - shaft))
        path.line(to: NSPoint(x: c + arm - 1.8, y: c - head))
        path.line(to: NSPoint(x: c + arm + 1.4, y: c))
        path.line(to: NSPoint(x: c + arm - 1.8, y: c + head))
        path.line(to: NSPoint(x: c + arm - 1.8, y: c + shaft))
        path.line(to: NSPoint(x: c + shaft, y: c + shaft))
        // Back to top
        path.line(to: NSPoint(x: c + shaft, y: c + arm - 1.8))
        path.line(to: NSPoint(x: c + head, y: c + arm - 1.8))
        path.close()

        NSColor.white.setStroke()
        path.lineWidth = 2.0
        path.lineJoinStyle = .round
        path.stroke()

        NSColor.black.setFill()
        path.fill()

        return img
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
