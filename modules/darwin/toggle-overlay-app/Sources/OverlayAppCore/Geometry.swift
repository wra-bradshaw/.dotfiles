import Foundation

public enum Geometry {
    /// Minimum fraction of a window's area that must intersect active displays
    /// for the window to be considered visibly on-screen (not stashed).
    public static let defaultOnScreenThreshold: Double = 0.15

    /// Small edge anchor in pixels so macOS WindowServer doesn't clamp a stashed
    /// window back onto the desktop. Placed on the outer edge of the display union
    /// so it never bleeds onto an adjacent monitor.
    public static let stashEdgeAnchor: Double = 2.0

    public static func primaryDisplay(from displays: [DisplayInfo]) -> DisplayInfo {
        if let main = displays.first(where: \.isMain) {
            return main
        }
        if let first = displays.first {
            return first
        }
        return DisplayInfo(id: 0, bounds: Rect(x: 0, y: 0, width: 1440, height: 900), isMain: true)
    }

    public static func display(containing point: Point, in displays: [DisplayInfo]) -> DisplayInfo {
        if let match = displays.first(where: { $0.bounds.contains(point) }) {
            return match
        }
        return primaryDisplay(from: displays)
    }

    public static func display(forWindow frame: Rect, in displays: [DisplayInfo]) -> DisplayInfo {
        guard !displays.isEmpty else {
            return primaryDisplay(from: displays)
        }

        var bestDisplay: DisplayInfo?
        var bestArea: Double = 0

        for display in displays {
            if let inter = frame.intersection(with: display.bounds) {
                if inter.area > bestArea {
                    bestArea = inter.area
                    bestDisplay = display
                }
            }
        }

        if let bestDisplay {
            return bestDisplay
        }

        return display(containing: frame.center, in: displays)
    }

    /// Approximate fraction of the window's area intersecting any active display.
    /// (Active displays in macOS do not overlap, so summing intersections is exact.)
    public static func visibleFraction(of frame: Rect, in displays: [DisplayInfo]) -> Double {
        let totalArea = frame.area
        guard totalArea > 0 else { return 0 }

        var visibleArea: Double = 0
        for display in displays {
            if let inter = frame.intersection(with: display.bounds) {
                visibleArea += inter.area
            }
        }
        return min(1.0, visibleArea / totalArea)
    }

    public static func isSubstantiallyOnScreen(
        _ frame: Rect,
        in displays: [DisplayInfo],
        threshold: Double = defaultOnScreenThreshold
    ) -> Bool {
        visibleFraction(of: frame, in: displays) >= threshold
    }

    /// Computes a stash origin guaranteed not to spill onto an adjacent monitor.
    /// Chooses the nearest outer edge (left or right) of the display union.
    public static func stashOrigin(for frame: Rect, in displays: [DisplayInfo]) -> Point {
        guard !displays.isEmpty else {
            return Point(x: 1440.0 - stashEdgeAnchor, y: frame.y)
        }

        let rightmostDisplay = displays.max(by: { $0.bounds.maxX < $1.bounds.maxX })!
        let leftmostDisplay = displays.min(by: { $0.bounds.minX < $1.bounds.minX })!

        let distToRight = abs(rightmostDisplay.bounds.maxX - frame.center.x)
        let distToLeft = abs(frame.center.x - leftmostDisplay.bounds.minX)

        if distToRight <= distToLeft {
            let clampedY = clampY(frame.y, height: frame.height, to: rightmostDisplay.bounds)
            return Point(x: rightmostDisplay.bounds.maxX - stashEdgeAnchor, y: clampedY)
        } else {
            let clampedY = clampY(frame.y, height: frame.height, to: leftmostDisplay.bounds)
            return Point(x: leftmostDisplay.bounds.minX - frame.width + stashEdgeAnchor, y: clampedY)
        }
    }

    /// Clamps a restored frame so it remains usable even if monitors were disconnected or resized.
    public static func clampedFrame(_ frame: Rect, in displays: [DisplayInfo]) -> Rect {
        let targetDisplay = display(forWindow: frame, in: displays)
        let bounds = targetDisplay.bounds

        let width = min(max(frame.width, 100), bounds.width)
        let height = min(max(frame.height, 100), bounds.height)

        let minX = bounds.minX
        let maxX = max(minX, bounds.maxX - width)
        let minY = bounds.minY
        let maxY = max(minY, bounds.maxY - height)

        let clampedX = min(max(frame.x, minX), maxX)
        let clampedY = min(max(frame.y, minY), maxY)

        return Rect(x: clampedX, y: clampedY, width: width, height: height)
    }

    public static func centeredOrigin(for size: Size, on display: DisplayInfo) -> Point {
        let bounds = display.bounds
        let x = bounds.minX + max(0, (bounds.width - size.width) / 2.0)
        let y = bounds.minY + max(0, (bounds.height - size.height) / 2.0)
        return Point(x: x, y: y)
    }

    private static func clampY(_ y: Double, height: Double, to bounds: Rect) -> Double {
        let minY = bounds.minY + 25.0
        let maxY = max(minY, bounds.maxY - min(height, 100.0))
        return min(max(y, minY), maxY)
    }
}
