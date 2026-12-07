import CoreGraphics

public enum CursorController {
    public static func warp(to point: Point) {
        CGWarpMouseCursorPosition(point.cgPoint)
        CGAssociateMouseAndMouseCursorPosition(1)
    }
}
