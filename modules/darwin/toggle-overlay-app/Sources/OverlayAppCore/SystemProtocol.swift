import Foundation

public protocol WindowSystem: Sendable {
    func isAccessibilityTrusted() -> Bool
    func activeDisplays() -> [DisplayInfo]
    func cursorLocation() -> Point?

    func runningApps(bundleID: String) -> [RunningAppSnapshot]
    func runningApp(pid: Int32) -> RunningAppSnapshot?
    func frontmostApp() -> RunningAppSnapshot?

    func windows(forPID pid: Int32) -> [WindowSnapshot]
    func onScreenWindows() -> [OnScreenWindowInfo]

    @discardableResult
    func setHidden(_ hidden: Bool, forPID pid: Int32) -> Bool

    @discardableResult
    func activate(pid: Int32, raiseWindowID: UInt32?) -> Bool

    @discardableResult
    func setWindowFrame(
        pid: Int32,
        windowIndex: Int,
        windowID: UInt32?,
        origin: Point?,
        size: Size?
    ) -> Bool

    @discardableResult
    func setWindowMinimized(
        pid: Int32,
        windowIndex: Int,
        windowID: UInt32?,
        minimized: Bool
    ) -> Bool

    func moveCursor(to point: Point)

    @discardableResult
    func openApplication(bundleID: String) -> Bool
}

public protocol StateRepository: Sendable {
    var directoryPath: String { get }
    func load(bundleID: String) -> StashedOverlayState?
    func save(_ state: StashedOverlayState, bundleID: String) throws
    func remove(bundleID: String)
    func listSavedBundles() -> [String]
}

public protocol LockManager: Sendable {
    func withLock<T>(bundleID: String, timeoutSeconds: Double, _ body: () throws -> T) throws -> T
}

public protocol Sleeper: Sendable {
    func sleep(milliseconds: Int)
}

public protocol OverlayLogger: Sendable {
    var logPath: String { get }
    func log(bundleID: String, message: String)
}
