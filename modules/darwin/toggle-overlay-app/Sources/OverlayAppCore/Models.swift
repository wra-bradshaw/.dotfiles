import CoreGraphics
import Foundation

public struct Point: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public init(_ cgPoint: CGPoint) {
        self.x = Double(cgPoint.x)
        self.y = Double(cgPoint.y)
    }

    public var cgPoint: CGPoint {
        CGPoint(x: x, y: y)
    }
}

public struct Size: Codable, Equatable, Sendable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }

    public init(_ cgSize: CGSize) {
        self.width = Double(cgSize.width)
        self.height = Double(cgSize.height)
    }

    public var cgSize: CGSize {
        CGSize(width: width, height: height)
    }
}

public struct Rect: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public init(origin: Point, size: Size) {
        self.x = origin.x
        self.y = origin.y
        self.width = size.width
        self.height = size.height
    }

    public init(_ cgRect: CGRect) {
        self.x = Double(cgRect.origin.x)
        self.y = Double(cgRect.origin.y)
        self.width = Double(cgRect.size.width)
        self.height = Double(cgRect.size.height)
    }

    public var origin: Point { Point(x: x, y: y) }
    public var size: Size { Size(width: width, height: height) }
    public var minX: Double { x }
    public var maxX: Double { x + width }
    public var minY: Double { y }
    public var maxY: Double { y + height }
    public var area: Double { max(0, width) * max(0, height) }
    public var center: Point { Point(x: x + width / 2.0, y: y + height / 2.0) }
    public var cgRect: CGRect { CGRect(x: x, y: y, width: width, height: height) }

    public func contains(_ point: Point) -> Bool {
        point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY
    }

    public func intersection(with other: Rect) -> Rect? {
        let left = max(minX, other.minX)
        let right = min(maxX, other.maxX)
        let top = max(minY, other.minY)
        let bottom = min(maxY, other.maxY)
        guard right > left, bottom > top else { return nil }
        return Rect(x: left, y: top, width: right - left, height: bottom - top)
    }
}

public struct DisplayInfo: Codable, Equatable, Sendable {
    public var id: UInt32
    public var bounds: Rect
    public var isMain: Bool

    public init(id: UInt32, bounds: Rect, isMain: Bool = false) {
        self.id = id
        self.bounds = bounds
        self.isMain = isMain
    }
}

public enum HideStrategy: String, Codable, Equatable, Sendable {
    case auto
    case hide
    case stash
}

public enum OverlayCommand: String, Codable, Equatable, Sendable {
    case toggle
    case show
    case hide
    case status
}

public struct WindowSnapshot: Codable, Equatable, Sendable {
    public var index: Int
    public var windowID: UInt32?
    public var title: String?
    public var frame: Rect
    public var isMinimized: Bool
    public var isStandard: Bool
    public var isOnScreen: Bool

    public init(
        index: Int,
        windowID: UInt32?,
        title: String?,
        frame: Rect,
        isMinimized: Bool = false,
        isStandard: Bool = true,
        isOnScreen: Bool = true
    ) {
        self.index = index
        self.windowID = windowID
        self.title = title
        self.frame = frame
        self.isMinimized = isMinimized
        self.isStandard = isStandard
        self.isOnScreen = isOnScreen
    }

    public var isManageable: Bool {
        isStandard && frame.width > 1 && frame.height > 1
    }
}

public struct OnScreenWindowInfo: Codable, Equatable, Sendable {
    public var windowID: UInt32
    public var ownerPID: Int32
    public var layer: Int
    public var bounds: Rect
    public var alpha: Double

    public init(
        windowID: UInt32,
        ownerPID: Int32,
        layer: Int,
        bounds: Rect,
        alpha: Double = 1.0
    ) {
        self.windowID = windowID
        self.ownerPID = ownerPID
        self.layer = layer
        self.bounds = bounds
        self.alpha = alpha
    }
}

public struct RunningAppSnapshot: Codable, Equatable, Sendable {
    public var pid: Int32
    public var bundleID: String
    public var isHidden: Bool
    public var isFrontmost: Bool
    public var isRegular: Bool
    public var isTerminated: Bool

    public init(
        pid: Int32,
        bundleID: String,
        isHidden: Bool = false,
        isFrontmost: Bool = false,
        isRegular: Bool = true,
        isTerminated: Bool = false
    ) {
        self.pid = pid
        self.bundleID = bundleID
        self.isHidden = isHidden
        self.isFrontmost = isFrontmost
        self.isRegular = isRegular
        self.isTerminated = isTerminated
    }

    public var isRegularFocusable: Bool {
        !isTerminated && !bundleID.isEmpty && isRegular
    }
}

public struct SavedWindowFrame: Codable, Equatable, Sendable {
    public var windowID: UInt32?
    public var title: String?
    public var index: Int
    public var frame: Rect
    public var stashedOrigin: Point

    public init(
        windowID: UInt32?,
        title: String?,
        index: Int,
        frame: Rect,
        stashedOrigin: Point
    ) {
        self.windowID = windowID
        self.title = title
        self.index = index
        self.frame = frame
        self.stashedOrigin = stashedOrigin
    }
}

public struct StashedOverlayState: Codable, Equatable, Sendable {
    public var version: Int
    public var bundleID: String
    public var pid: Int32
    public var savedAt: Date
    public var windows: [SavedWindowFrame]

    public init(
        version: Int = 2,
        bundleID: String,
        pid: Int32,
        savedAt: Date = Date(),
        windows: [SavedWindowFrame]
    ) {
        self.version = version
        self.bundleID = bundleID
        self.pid = pid
        self.savedAt = savedAt
        self.windows = windows
    }
}

public struct OverlayActionResult: Codable, Equatable, Sendable {
    public var action: String
    public var bundleID: String
    public var pid: Int32?
    public var strategyUsed: String?
    public var windowsAffected: Int
    public var focusedBelowBundleID: String?
    public var verified: Bool
    public var details: String?

    public init(
        action: String,
        bundleID: String,
        pid: Int32? = nil,
        strategyUsed: String? = nil,
        windowsAffected: Int = 0,
        focusedBelowBundleID: String? = nil,
        verified: Bool = true,
        details: String? = nil
    ) {
        self.action = action
        self.bundleID = bundleID
        self.pid = pid
        self.strategyUsed = strategyUsed
        self.windowsAffected = windowsAffected
        self.focusedBelowBundleID = focusedBelowBundleID
        self.verified = verified
        self.details = details
    }
}

public struct OverlayStatus: Codable, Equatable, Sendable {
    public var bundleID: String
    public var isRunning: Bool
    public var pid: Int32?
    public var isHidden: Bool
    public var isFrontmost: Bool
    public var hasSavedState: Bool
    public var isStashed: Bool
    public var visibleWindowCount: Int
    public var windows: [WindowSnapshot]

    public init(
        bundleID: String,
        isRunning: Bool,
        pid: Int32?,
        isHidden: Bool,
        isFrontmost: Bool,
        hasSavedState: Bool,
        isStashed: Bool,
        visibleWindowCount: Int,
        windows: [WindowSnapshot]
    ) {
        self.bundleID = bundleID
        self.isRunning = isRunning
        self.pid = pid
        self.isHidden = isHidden
        self.isFrontmost = isFrontmost
        self.hasSavedState = hasSavedState
        self.isStashed = isStashed
        self.visibleWindowCount = visibleWindowCount
        self.windows = windows
    }
}

public struct DoctorReport: Codable, Equatable, Sendable {
    public var accessibilityTrusted: Bool
    public var displays: [DisplayInfo]
    public var stateDirectory: String
    public var savedBundles: [String]
    public var logPath: String

    public init(
        accessibilityTrusted: Bool,
        displays: [DisplayInfo],
        stateDirectory: String,
        savedBundles: [String],
        logPath: String
    ) {
        self.accessibilityTrusted = accessibilityTrusted
        self.displays = displays
        self.stateDirectory = stateDirectory
        self.savedBundles = savedBundles
        self.logPath = logPath
    }
}

public enum OverlayError: Error, LocalizedError, Equatable, Sendable {
    case accessibilityNotTrusted
    case lockBusy(bundleID: String)
    case applicationNotFound(bundleID: String)
    case launchTimedOut(bundleID: String)
    case noWindows(bundleID: String)
    case stateWriteFailed(String)

    public var exitCode: Int32 {
        switch self {
        case .accessibilityNotTrusted: return 77
        case .lockBusy: return 75
        case .applicationNotFound: return 1
        case .launchTimedOut: return 1
        case .noWindows: return 2
        case .stateWriteFailed: return 3
        }
    }

    public var errorDescription: String? {
        switch self {
        case .accessibilityNotTrusted:
            return "Accessibility permission is not granted for this process."
        case .lockBusy(let bundleID):
            return "Another toggle operation is already in progress for \(bundleID)."
        case .applicationNotFound(let bundleID):
            return "No application found for bundle identifier \(bundleID)."
        case .launchTimedOut(let bundleID):
            return "Timed out waiting for \(bundleID) to launch."
        case .noWindows(let bundleID):
            return "Application \(bundleID) has no manageable windows."
        case .stateWriteFailed(let msg):
            return "Failed to persist overlay state: \(msg)"
        }
    }
}
