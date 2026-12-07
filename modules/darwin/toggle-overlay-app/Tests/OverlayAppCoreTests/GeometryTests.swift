import OverlayAppCore
import Testing

@Suite("Geometry")
struct GeometryTests {
    let mainDisplay = DisplayInfo(
        id: 1,
        bounds: Rect(x: 0, y: 0, width: 1680, height: 1050),
        isMain: true
    )

    let rightDisplay = DisplayInfo(
        id: 2,
        bounds: Rect(x: 1680, y: 0, width: 1920, height: 1080),
        isMain: false
    )

    @Test("Visible fraction distinguishes on-screen from stashed 5px sliver")
    func visibleFractionSingleDisplay() {
        let onScreen = Rect(x: 200, y: 100, width: 1000, height: 600)
        #expect(abs(Geometry.visibleFraction(of: onScreen, in: [mainDisplay]) - 1.0) < 0.001)
        #expect(Geometry.isSubstantiallyOnScreen(onScreen, in: [mainDisplay]))

        // Legacy 5px sliver at x = 1675 on 1680-wide display
        let stashed = Rect(x: 1675, y: 115, width: 1238, height: 600)
        let frac = Geometry.visibleFraction(of: stashed, in: [mainDisplay])
        #expect(frac < 0.01)
        #expect(!Geometry.isSubstantiallyOnScreen(stashed, in: [mainDisplay]))
    }

    @Test("Multi-display stash never bleeds onto adjacent monitor")
    func multiDisplayStashNeverBleedsOntoAdjacentMonitor() {
        let displays = [mainDisplay, rightDisplay]
        let frame = Rect(x: 1000, y: 200, width: 600, height: 500)
        let stashedOrigin = Geometry.stashOrigin(for: frame, in: displays)
        let stashedRect = Rect(origin: stashedOrigin, size: frame.size)

        #expect(!Geometry.isSubstantiallyOnScreen(stashedRect, in: displays))
        #expect(Geometry.visibleFraction(of: stashedRect, in: displays) < 0.01)
    }

    @Test("Multi-display stash from right display uses right outer edge")
    func multiDisplayStashFromRightDisplayUsesRightOuterEdge() {
        let displays = [mainDisplay, rightDisplay]
        let frame = Rect(x: 2200, y: 200, width: 800, height: 500)
        let stashedOrigin = Geometry.stashOrigin(for: frame, in: displays)

        #expect(abs(stashedOrigin.x - (3600.0 - Geometry.stashEdgeAnchor)) < 0.001)
    }

    @Test("Clamped frame handles disconnected external monitor")
    func clampedFrameHandlesDisconnectedExternalMonitor() {
        let saved = Rect(x: 2200, y: 200, width: 800, height: 500)
        let clamped = Geometry.clampedFrame(saved, in: [mainDisplay])

        #expect(Geometry.isSubstantiallyOnScreen(clamped, in: [mainDisplay]))
        #expect(clamped.minX >= mainDisplay.bounds.minX)
        #expect(clamped.maxX <= mainDisplay.bounds.maxX)
    }

    @Test("Centered origin centers window on display")
    func centeredOrigin() {
        let origin = Geometry.centeredOrigin(for: Size(width: 800, height: 600), on: mainDisplay)
        #expect(abs(origin.x - 440) < 0.001)
        #expect(abs(origin.y - 225) < 0.001)
    }
}
