import Foundation
import OverlayAppCore
import Testing

private final class NoopSleeper: Sleeper, Sendable {
    func sleep(milliseconds: Int) {}
}

private final class NoopLockManager: LockManager, Sendable {
    func withLock<T>(bundleID: String, timeoutSeconds: Double, _ body: () throws -> T) throws -> T {
        try body()
    }
}

private final class MemoryLogger: OverlayLogger, @unchecked Sendable {
    let logPath = "/dev/null"
    var entries: [String] = []
    func log(bundleID: String, message: String) {
        entries.append("\(bundleID): \(message)")
    }
}

private final class MemoryStateStore: StateRepository, @unchecked Sendable {
    let directoryPath = "/tmp/memory"
    var states: [String: StashedOverlayState] = [:]

    func load(bundleID: String) -> StashedOverlayState? { states[bundleID] }
    func save(_ state: StashedOverlayState, bundleID: String) throws { states[bundleID] = state }
    func remove(bundleID: String) { states.removeValue(forKey: bundleID) }
    func listSavedBundles() -> [String] { states.keys.sorted() }
}

private final class MockWindowSystem: WindowSystem, @unchecked Sendable {
    var trusted = true
    var displays: [DisplayInfo] = [
        DisplayInfo(id: 1, bounds: Rect(x: 0, y: 0, width: 1680, height: 1050), isMain: true),
    ]
    var cursor: Point? = Point(x: 840, y: 525)
    var apps: [Int32: RunningAppSnapshot] = [:]
    var appWindows: [Int32: [WindowSnapshot]] = [:]
    var frontPID: Int32?
    var zOrderPIDs: [Int32] = []

    var pidsIgnoringNativeHide: Set<Int32> = []
    var launchableBundles: [String: (pid: Int32, frame: Rect)] = [:]

    var movedCursorTo: [Point] = []
    var openedBundles: [String] = []
    var activatedPIDs: [Int32] = []

    func isAccessibilityTrusted() -> Bool { trusted }
    func activeDisplays() -> [DisplayInfo] { displays }
    func cursorLocation() -> Point? { cursor }

    func runningApps(bundleID: String) -> [RunningAppSnapshot] {
        apps.values
            .filter { $0.bundleID == bundleID && !$0.isTerminated }
            .map { updatedFrontmost($0) }
    }

    func runningApp(pid: Int32) -> RunningAppSnapshot? {
        apps[pid].map { updatedFrontmost($0) }
    }

    func frontmostApp() -> RunningAppSnapshot? {
        guard let frontPID, let app = apps[frontPID] else { return nil }
        return updatedFrontmost(app)
    }

    func windows(forPID pid: Int32) -> [WindowSnapshot] {
        appWindows[pid] ?? []
    }

    func onScreenWindows() -> [OnScreenWindowInfo] {
        var result: [OnScreenWindowInfo] = []
        let orderedPIDs = zOrderPIDs.isEmpty ? Array(apps.keys) : zOrderPIDs
        for pid in orderedPIDs {
            guard let app = apps[pid], !app.isTerminated else { continue }
            let hiddenEffectively = app.isHidden && !pidsIgnoringNativeHide.contains(pid)
            if hiddenEffectively { continue }
            for win in (appWindows[pid] ?? []) where !win.isMinimized && win.isOnScreen {
                result.append(
                    OnScreenWindowInfo(
                        windowID: win.windowID ?? UInt32(win.index + 1),
                        ownerPID: pid,
                        layer: 0,
                        bounds: win.frame,
                        alpha: 1.0
                    )
                )
            }
        }
        return result
    }

    @discardableResult
    func setHidden(_ hidden: Bool, forPID pid: Int32) -> Bool {
        guard var app = apps[pid] else { return false }
        app.isHidden = hidden
        apps[pid] = app

        if !pidsIgnoringNativeHide.contains(pid) {
            if var wins = appWindows[pid] {
                for i in wins.indices {
                    wins[i].isOnScreen = !hidden
                }
                appWindows[pid] = wins
            }
            if hidden && frontPID == pid {
                frontPID = zOrderPIDs.first(where: { $0 != pid && !(apps[$0]?.isHidden ?? true) })
            }
        }
        return true
    }

    @discardableResult
    func activate(pid: Int32, raiseWindowID: UInt32?) -> Bool {
        guard var app = apps[pid] else { return false }
        app.isHidden = false
        apps[pid] = app
        frontPID = pid
        zOrderPIDs.removeAll { $0 == pid }
        zOrderPIDs.insert(pid, at: 0)
        activatedPIDs.append(pid)
        return true
    }

    @discardableResult
    func setWindowFrame(
        pid: Int32,
        windowIndex: Int,
        windowID: UInt32?,
        origin: Point?,
        size: Size?
    ) -> Bool {
        guard var wins = appWindows[pid] else { return false }
        let idx: Int?
        if let windowID {
            idx = wins.firstIndex(where: { $0.windowID == windowID })
        } else if windowIndex >= 0 && windowIndex < wins.count {
            idx = windowIndex
        } else {
            idx = nil
        }
        guard let i = idx else { return false }
        if let origin {
            wins[i].frame.x = origin.x
            wins[i].frame.y = origin.y
        }
        if let size {
            wins[i].frame.width = size.width
            wins[i].frame.height = size.height
        }
        appWindows[pid] = wins
        return true
    }

    @discardableResult
    func setWindowMinimized(
        pid: Int32,
        windowIndex: Int,
        windowID: UInt32?,
        minimized: Bool
    ) -> Bool {
        guard var wins = appWindows[pid] else { return false }
        let idx = windowID.flatMap { id in wins.firstIndex(where: { $0.windowID == id }) } ?? windowIndex
        guard idx >= 0 && idx < wins.count else { return false }
        wins[idx].isMinimized = minimized
        wins[idx].isOnScreen = !minimized
        appWindows[pid] = wins
        return true
    }

    func moveCursor(to point: Point) {
        movedCursorTo.append(point)
        cursor = point
    }

    @discardableResult
    func openApplication(bundleID: String) -> Bool {
        openedBundles.append(bundleID)
        guard let spec = launchableBundles[bundleID] else { return false }
        apps[spec.pid] = RunningAppSnapshot(pid: spec.pid, bundleID: bundleID)
        appWindows[spec.pid] = [
            WindowSnapshot(index: 0, windowID: UInt32(spec.pid), title: bundleID, frame: spec.frame),
        ]
        frontPID = spec.pid
        zOrderPIDs.removeAll { $0 == spec.pid }
        zOrderPIDs.insert(spec.pid, at: 0)
        return true
    }

    private func updatedFrontmost(_ app: RunningAppSnapshot) -> RunningAppSnapshot {
        var copy = app
        copy.isFrontmost = (frontPID == app.pid)
        return copy
    }
}

@Suite("OverlayController")
struct OverlayControllerTests {
    private func makeController(
        system: MockWindowSystem,
        store: MemoryStateStore = MemoryStateStore()
    ) -> (OverlayController, MemoryStateStore, MemoryLogger) {
        let logger = MemoryLogger()
        let controller = OverlayController(
            system: system,
            stateStore: store,
            lockManager: NoopLockManager(),
            sleeper: NoopSleeper(),
            logger: logger
        )
        return (controller, store, logger)
    }

    @Test("Throws when Accessibility permission is denied")
    func accessibilityDeniedThrows() {
        let sys = MockWindowSystem()
        sys.trusted = false
        let (controller, _, _) = makeController(system: sys)

        #expect(throws: OverlayError.accessibilityNotTrusted) {
            try controller.execute(command: .toggle, bundleID: "com.apple.Music")
        }
    }

    @Test("Launches app and warps cursor when not running")
    func toggleLaunchesAppWhenNotRunning() throws {
        let sys = MockWindowSystem()
        sys.launchableBundles["com.apple.Music"] = (pid: 500, frame: Rect(x: 400, y: 100, width: 800, height: 600))
        let (controller, _, _) = makeController(system: sys)

        let result = try controller.execute(command: .toggle, bundleID: "com.apple.Music")
        #expect(result.action == "open")
        #expect(result.pid == 500)
        #expect(result.verified)
        #expect(sys.movedCursorTo.last == Point(x: 800, y: 400))
    }

    @Test("Uses native hide when verified and unhides on next toggle")
    func toggleUsesNativeHideWhenVerified() throws {
        let sys = MockWindowSystem()
        sys.apps[100] = RunningAppSnapshot(pid: 100, bundleID: "com.apple.Music")
        sys.appWindows[100] = [
            WindowSnapshot(index: 0, windowID: 1001, title: "Music", frame: Rect(x: 400, y: 100, width: 800, height: 600)),
        ]
        sys.apps[200] = RunningAppSnapshot(pid: 200, bundleID: "com.superlogical.rex")
        sys.appWindows[200] = [
            WindowSnapshot(index: 0, windowID: 2001, title: "Rex", frame: Rect(x: 0, y: 30, width: 1100, height: 1000)),
        ]
        sys.frontPID = 100
        sys.zOrderPIDs = [100, 200]

        let (controller, store, _) = makeController(system: sys)

        let hideResult = try controller.execute(command: .toggle, bundleID: "com.apple.Music")
        #expect(hideResult.action == "hide")
        #expect(hideResult.strategyUsed == "hide")
        #expect(hideResult.verified)
        #expect(sys.apps[100]?.isHidden == true)
        #expect(store.load(bundleID: "com.apple.Music") == nil)

        let showResult = try controller.execute(command: .toggle, bundleID: "com.apple.Music")
        #expect(showResult.action == "unhide")
        #expect(showResult.verified)
        #expect(sys.frontPID == 100)
        #expect(sys.movedCursorTo.last == Point(x: 800, y: 400))
    }

    @Test("Chromium PWA falls back to stash and restores by windowID despite index shift")
    func chromiumPWAFallsBackToStashAndRestoresByWindowID() throws {
        let sys = MockWindowSystem()
        let gmailBundle = "net.imput.helium.app.fmgjjmmmlfnkbppncabfkddbjimcfncm"
        sys.apps[300] = RunningAppSnapshot(pid: 300, bundleID: gmailBundle)
        sys.pidsIgnoringNativeHide.insert(300)
        let originalFrame = Rect(x: 280, y: 115, width: 1120, height: 850)
        sys.appWindows[300] = [
            WindowSnapshot(index: 0, windowID: 38205, title: "Gmail", frame: originalFrame),
        ]
        sys.apps[200] = RunningAppSnapshot(pid: 200, bundleID: "com.superlogical.rex")
        sys.appWindows[200] = [
            WindowSnapshot(index: 0, windowID: 2001, title: "Rex", frame: Rect(x: 0, y: 30, width: 1100, height: 1000)),
        ]
        sys.frontPID = 300
        sys.zOrderPIDs = [300, 200]

        let (controller, store, _) = makeController(system: sys)

        let stashResult = try controller.execute(command: .toggle, bundleID: gmailBundle)
        #expect(stashResult.action == "stash")
        #expect(stashResult.strategyUsed == "stash")
        #expect(stashResult.focusedBelowBundleID == "com.superlogical.rex")
        #expect(stashResult.verified)
        #expect(sys.apps[300]?.isHidden == false)
        #expect(store.load(bundleID: gmailBundle) != nil)

        // Simulate window array index shift
        let stashedWin = sys.appWindows[300]![0]
        sys.appWindows[300] = [
            WindowSnapshot(index: 0, windowID: 99999, title: "Popup", frame: Rect(x: 1678, y: 100, width: 300, height: 200)),
            WindowSnapshot(index: 1, windowID: 38205, title: "Gmail", frame: stashedWin.frame),
        ]

        let restoreResult = try controller.execute(command: .toggle, bundleID: gmailBundle)
        #expect(restoreResult.action == "restore")
        #expect(restoreResult.verified)
        #expect(store.load(bundleID: gmailBundle) == nil)
        let restoredGmail = sys.appWindows[300]!.first(where: { $0.windowID == 38205 })
        #expect(restoredGmail?.frame == originalFrame)
    }

    @Test("Focus-below skips other stashed off-screen overlay apps")
    func focusBelowSkipsOtherStashedOverlayApps() throws {
        let sys = MockWindowSystem()
        sys.apps[100] = RunningAppSnapshot(pid: 100, bundleID: "com.apple.iCal")
        sys.pidsIgnoringNativeHide.insert(100)
        sys.appWindows[100] = [
            WindowSnapshot(index: 0, windowID: 1001, title: "Calendar", frame: Rect(x: 200, y: 100, width: 1000, height: 800)),
        ]
        sys.apps[150] = RunningAppSnapshot(pid: 150, bundleID: "com.apple.Music")
        sys.appWindows[150] = [
            WindowSnapshot(index: 0, windowID: 1501, title: "Music", frame: Rect(x: 1675, y: 115, width: 1238, height: 600)),
        ]
        sys.apps[200] = RunningAppSnapshot(pid: 200, bundleID: "com.superlogical.rex")
        sys.appWindows[200] = [
            WindowSnapshot(index: 0, windowID: 2001, title: "Rex", frame: Rect(x: 0, y: 30, width: 1100, height: 1000)),
        ]
        sys.frontPID = 100
        sys.zOrderPIDs = [100, 150, 200]

        let (controller, _, _) = makeController(system: sys)
        let result = try controller.execute(command: .toggle, bundleID: "com.apple.iCal")

        #expect(result.focusedBelowBundleID == "com.superlogical.rex")
        #expect(sys.frontPID == 200)
    }

    @Test("Stale state file is reconciled when app is already visible and frontmost")
    func staleStateFileIsReconciled() throws {
        let sys = MockWindowSystem()
        sys.apps[100] = RunningAppSnapshot(pid: 100, bundleID: "com.apple.Music")
        sys.appWindows[100] = [
            WindowSnapshot(index: 0, windowID: 1001, title: "Music", frame: Rect(x: 400, y: 100, width: 800, height: 600)),
        ]
        sys.frontPID = 100
        sys.zOrderPIDs = [100]

        let store = MemoryStateStore()
        try store.save(
            StashedOverlayState(
                bundleID: "com.apple.Music",
                pid: 99,
                windows: [
                    SavedWindowFrame(
                        windowID: nil,
                        title: nil,
                        index: 0,
                        frame: Rect(x: 50, y: 50, width: 500, height: 400),
                        stashedOrigin: Point(x: 1675, y: 50)
                    ),
                ]
            ),
            bundleID: "com.apple.Music"
        )

        let (controller, _, _) = makeController(system: sys, store: store)
        let result = try controller.execute(command: .toggle, bundleID: "com.apple.Music")

        #expect(result.action == "hide")
        #expect(store.load(bundleID: "com.apple.Music") == nil)
    }

    @Test("Orphan off-screen window is recovered without state file")
    func orphanOffScreenWindowIsRecovered() throws {
        let sys = MockWindowSystem()
        sys.apps[100] = RunningAppSnapshot(pid: 100, bundleID: "com.apple.Music")
        sys.appWindows[100] = [
            WindowSnapshot(index: 0, windowID: 1001, title: "Music", frame: Rect(x: 1675, y: 115, width: 800, height: 600)),
        ]
        sys.frontPID = 200

        let (controller, _, _) = makeController(system: sys)
        let result = try controller.execute(command: .toggle, bundleID: "com.apple.Music")

        #expect(result.action == "recover")
        let recoveredFrame = sys.appWindows[100]![0].frame
        #expect(Geometry.isSubstantiallyOnScreen(recoveredFrame, in: sys.displays))
    }

    @Test("Running app with zero windows is reopened")
    func runningAppWithZeroWindowsIsReopened() throws {
        let sys = MockWindowSystem()
        sys.apps[100] = RunningAppSnapshot(pid: 100, bundleID: "com.apple.iCal")
        sys.appWindows[100] = []
        sys.launchableBundles["com.apple.iCal"] = (pid: 100, frame: Rect(x: 200, y: 100, width: 1000, height: 800))
        sys.frontPID = 200

        let (controller, _, _) = makeController(system: sys)
        let result = try controller.execute(command: .toggle, bundleID: "com.apple.iCal")

        #expect(result.action == "reopen")
        #expect(sys.openedBundles == ["com.apple.iCal"])
        #expect(sys.frontPID == 100)
    }

    @Test("Minimized window is unminimized and activated")
    func minimizedWindowIsUnminimized() throws {
        let sys = MockWindowSystem()
        sys.apps[100] = RunningAppSnapshot(pid: 100, bundleID: "com.apple.Music")
        sys.appWindows[100] = [
            WindowSnapshot(
                index: 0,
                windowID: 1001,
                title: "Music",
                frame: Rect(x: 400, y: 100, width: 800, height: 600),
                isMinimized: true,
                isOnScreen: false
            ),
        ]
        sys.frontPID = 200

        let (controller, _, _) = makeController(system: sys)
        let result = try controller.execute(command: .toggle, bundleID: "com.apple.Music")

        #expect(result.action == "unminimize")
        #expect(sys.appWindows[100]?[0].isMinimized == false)
        #expect(sys.frontPID == 100)
    }

    @Test("Hiding a background overlay does not steal focus from the newly active app")
    func hidingBackgroundOverlayDoesNotStealFocus() throws {
        let sys = MockWindowSystem()
        // Overlay (Gmail PWA) is visible but NO LONGER frontmost because user clicked Rex
        sys.apps[300] = RunningAppSnapshot(pid: 300, bundleID: "net.imput.helium.app.gmail")
        sys.pidsIgnoringNativeHide.insert(300) // Force stash path
        sys.appWindows[300] = [
            WindowSnapshot(index: 0, windowID: 3001, title: "Gmail", frame: Rect(x: 280, y: 115, width: 1120, height: 850)),
        ]
        // Helium is in z-order between Gmail and Rex
        sys.apps[250] = RunningAppSnapshot(pid: 250, bundleID: "net.imput.helium")
        sys.appWindows[250] = [
            WindowSnapshot(index: 0, windowID: 2501, title: "Helium", frame: Rect(x: 571, y: 30, width: 1109, height: 1020)),
        ]
        // User clicked Rex
        sys.apps[200] = RunningAppSnapshot(pid: 200, bundleID: "com.superlogical.rex")
        sys.appWindows[200] = [
            WindowSnapshot(index: 0, windowID: 2001, title: "Rex", frame: Rect(x: 0, y: 30, width: 1100, height: 1000)),
        ]
        sys.frontPID = 200
        sys.zOrderPIDs = [200, 250, 300]

        let (controller, _, _) = makeController(system: sys)
        let result = try controller.execute(command: .hide, bundleID: "net.imput.helium.app.gmail")

        #expect(result.action == "stash")
        #expect(result.focusedBelowBundleID == nil)
        #expect(sys.frontPID == 200)
        #expect(sys.activatedPIDs.isEmpty)
    }

    @Test("FocusLossPolicy hides visible overlays on regular app activation and ignores accessory apps")
    func focusLossPolicyDecisions() {
        let sys = MockWindowSystem()
        sys.apps[100] = RunningAppSnapshot(pid: 100, bundleID: "com.apple.Music")
        sys.appWindows[100] = [
            WindowSnapshot(index: 0, windowID: 1001, title: "Music", frame: Rect(x: 400, y: 100, width: 800, height: 600)),
        ]
        sys.apps[101] = RunningAppSnapshot(pid: 101, bundleID: "com.apple.iCal", isHidden: true)
        sys.appWindows[101] = [
            WindowSnapshot(index: 0, windowID: 1011, title: "Calendar", frame: Rect(x: 200, y: 100, width: 1000, height: 800), isOnScreen: false),
        ]
        let (controller, _, _) = makeController(system: sys)
        let watched = ["com.apple.Music", "com.apple.iCal"]

        // Clicking a regular app (Rex) should auto-hide Music (visible), not Calendar (already hidden).
        let rex = RunningAppSnapshot(pid: 200, bundleID: "com.superlogical.rex", isRegular: true)
        let toHide = FocusLossPolicy.bundlesToAutoHide(
            watchedBundles: watched,
            activatedApp: rex,
            statusProvider: { controller.status(bundleID: $0) }
        )
        #expect(toHide == ["com.apple.Music"])

        // Opening an accessory app (Spotlight / 1Password Quick Access) should NOT dismiss Music.
        let spotlight = RunningAppSnapshot(pid: 999, bundleID: "com.apple.Spotlight", isRegular: false)
        let toHideOnAccessory = FocusLossPolicy.bundlesToAutoHide(
            watchedBundles: watched,
            activatedApp: spotlight,
            statusProvider: { controller.status(bundleID: $0) }
        )
        #expect(toHideOnAccessory.isEmpty)
    }
}
