import Foundation

public struct OverlayOptions: Sendable {
    public var strategy: HideStrategy
    public var warpCursor: Bool
    public var lockTimeoutSeconds: Double
    public var launchTimeoutMs: Int
    public var hideVerifyTimeoutMs: Int
    public var activateVerifyTimeoutMs: Int

    public init(
        strategy: HideStrategy = .auto,
        warpCursor: Bool = true,
        lockTimeoutSeconds: Double = 0.25,
        launchTimeoutMs: Int = 4000,
        hideVerifyTimeoutMs: Int = 180,
        activateVerifyTimeoutMs: Int = 180
    ) {
        self.strategy = strategy
        self.warpCursor = warpCursor
        self.lockTimeoutSeconds = lockTimeoutSeconds
        self.launchTimeoutMs = launchTimeoutMs
        self.hideVerifyTimeoutMs = hideVerifyTimeoutMs
        self.activateVerifyTimeoutMs = activateVerifyTimeoutMs
    }
}

public final class OverlayController: Sendable {
    private let system: WindowSystem
    private let stateStore: StateRepository
    private let lockManager: LockManager
    private let sleeper: Sleeper
    private let logger: OverlayLogger

    public init(
        system: WindowSystem,
        stateStore: StateRepository,
        lockManager: LockManager,
        sleeper: Sleeper,
        logger: OverlayLogger
    ) {
        self.system = system
        self.stateStore = stateStore
        self.lockManager = lockManager
        self.sleeper = sleeper
        self.logger = logger
    }

    public func doctor() -> DoctorReport {
        DoctorReport(
            accessibilityTrusted: system.isAccessibilityTrusted(),
            displays: system.activeDisplays(),
            stateDirectory: stateStore.directoryPath,
            savedBundles: stateStore.listSavedBundles(),
            logPath: logger.logPath
        )
    }

    public func status(bundleID: String) -> OverlayStatus {
        let displays = system.activeDisplays()
        let apps = system.runningApps(bundleID: bundleID)
        let savedState = stateStore.load(bundleID: bundleID)

        guard let app = selectPrimaryApp(from: apps) else {
            return OverlayStatus(
                bundleID: bundleID,
                isRunning: false,
                pid: nil,
                isHidden: false,
                isFrontmost: false,
                hasSavedState: savedState != nil,
                isStashed: false,
                visibleWindowCount: 0,
                windows: []
            )
        }

        let windows = system.windows(forPID: app.pid)
        let manageable = windows.filter(\.isManageable)
        let visibleCount = manageable.filter { !$0.isMinimized && $0.isOnScreen && Geometry.isSubstantiallyOnScreen($0.frame, in: displays) }.count
        let isStashed = !app.isHidden && !manageable.isEmpty && visibleCount == 0 && manageable.contains { !$0.isMinimized }
        let isFront = isAppFrontmost(app)

        return OverlayStatus(
            bundleID: bundleID,
            isRunning: true,
            pid: app.pid,
            isHidden: app.isHidden,
            isFrontmost: isFront,
            hasSavedState: savedState != nil,
            isStashed: isStashed,
            visibleWindowCount: visibleCount,
            windows: windows
        )
    }

    public func execute(
        command: OverlayCommand,
        bundleID: String,
        options: OverlayOptions = OverlayOptions()
    ) throws -> OverlayActionResult {
        guard system.isAccessibilityTrusted() else {
            logger.log(bundleID: bundleID, message: "event=error reason=accessibility-denied")
            throw OverlayError.accessibilityNotTrusted
        }

        return try lockManager.withLock(bundleID: bundleID, timeoutSeconds: options.lockTimeoutSeconds) {
            logger.log(bundleID: bundleID, message: "event=invoked command=\(command.rawValue) strategy=\(options.strategy.rawValue)")

            switch command {
            case .toggle:
                return try toggleLocked(bundleID: bundleID, options: options)
            case .show:
                return try showLocked(bundleID: bundleID, options: options)
            case .hide:
                return try hideLocked(bundleID: bundleID, options: options)
            case .status:
                let current = status(bundleID: bundleID)
                return OverlayActionResult(
                    action: "status",
                    bundleID: bundleID,
                    pid: current.pid,
                    windowsAffected: current.visibleWindowCount,
                    verified: true,
                    details: "running=\(current.isRunning) hidden=\(current.isHidden) frontmost=\(current.isFrontmost) stashed=\(current.isStashed)"
                )
            }
        }
    }

    // MARK: - Core State Machine

    private func toggleLocked(bundleID: String, options: OverlayOptions) throws -> OverlayActionResult {
        let displays = system.activeDisplays()
        let apps = system.runningApps(bundleID: bundleID)

        guard let app = selectPrimaryApp(from: apps) else {
            stateStore.remove(bundleID: bundleID)
            return try launchAndShow(bundleID: bundleID, options: options)
        }

        // If the app is natively hidden, always show/unhide it.
        if app.isHidden {
            return try showRunningApp(app, bundleID: bundleID, options: options)
        }

        let windows = system.windows(forPID: app.pid)
        let manageable = windows.filter(\.isManageable)
        let activeManageable = manageable.filter { !$0.isMinimized }
        let visibleOnScreen = activeManageable.filter {
            Geometry.isSubstantiallyOnScreen($0.frame, in: displays)
        }

        // Reconcile saved state against reality.
        if stateStore.load(bundleID: bundleID) != nil {
            if !visibleOnScreen.isEmpty {
                // Stale state file: windows are already visibly on-screen.
                logger.log(bundleID: bundleID, message: "event=reconcile action=drop-stale-state")
                stateStore.remove(bundleID: bundleID)
            } else {
                return try showRunningApp(app, bundleID: bundleID, options: options)
            }
        }

        // If no manageable windows are visibly on-screen (e.g. minimized, orphan off-screen, or 0 windows), show/recover.
        if visibleOnScreen.isEmpty {
            return try showRunningApp(app, bundleID: bundleID, options: options)
        }

        // Visible on-screen AND frontmost -> hide!
        if isAppFrontmost(app) {
            return try hideRunningApp(app, bundleID: bundleID, options: options)
        }

        // Visible on-screen but behind other windows -> bring to front!
        return try showRunningApp(app, bundleID: bundleID, options: options)
    }

    private func showLocked(bundleID: String, options: OverlayOptions) throws -> OverlayActionResult {
        let apps = system.runningApps(bundleID: bundleID)
        guard let app = selectPrimaryApp(from: apps) else {
            stateStore.remove(bundleID: bundleID)
            return try launchAndShow(bundleID: bundleID, options: options)
        }
        return try showRunningApp(app, bundleID: bundleID, options: options)
    }

    private func hideLocked(bundleID: String, options: OverlayOptions) throws -> OverlayActionResult {
        let displays = system.activeDisplays()
        let apps = system.runningApps(bundleID: bundleID)
        guard let app = selectPrimaryApp(from: apps) else {
            return OverlayActionResult(
                action: "noop",
                bundleID: bundleID,
                verified: true,
                details: "not-running"
            )
        }
        if app.isHidden || !hasVisibleOnScreenWindow(pid: app.pid, displays: displays) {
            return OverlayActionResult(
                action: "noop",
                bundleID: bundleID,
                pid: app.pid,
                verified: true,
                details: app.isHidden ? "already-hidden" : "not-visible"
            )
        }
        return try hideRunningApp(app, bundleID: bundleID, options: options)
    }

    // MARK: - Launch & Show

    private func launchAndShow(bundleID: String, options: OverlayOptions) throws -> OverlayActionResult {
        guard system.openApplication(bundleID: bundleID) else {
            logger.log(bundleID: bundleID, message: "action=open status=no-app-url")
            throw OverlayError.applicationNotFound(bundleID: bundleID)
        }

        logger.log(bundleID: bundleID, message: "action=open-requested status=ok")

        let stepMs = 50
        let maxSteps = max(1, options.launchTimeoutMs / stepMs)
        var launchedApp: RunningAppSnapshot?
        var windowAppeared = false
        var stepsAfterProcessAppeared = 0

        for _ in 0..<maxSteps {
            sleeper.sleep(milliseconds: stepMs)

            if let app = selectPrimaryApp(from: system.runningApps(bundleID: bundleID)) {
                launchedApp = app
                stepsAfterProcessAppeared += 1

                let windows = system.windows(forPID: app.pid).filter { $0.isManageable && !$0.isMinimized }
                if !windows.isEmpty {
                    windowAppeared = true
                    break
                }

                // Wait up to 1.5s after process appears for its first window before giving up on window wait.
                if stepsAfterProcessAppeared >= 30 {
                    break
                }
            }
        }

        guard let app = launchedApp else {
            logger.log(bundleID: bundleID, message: "action=open status=timed-out")
            throw OverlayError.launchTimedOut(bundleID: bundleID)
        }

        let windows = system.windows(forPID: app.pid).filter { $0.isManageable && !$0.isMinimized }
        let primaryWindow = windows.first
        let verified = activateAndVerify(
            app: app,
            raiseWindowID: primaryWindow?.windowID,
            options: options
        )

        if options.warpCursor, let targetFrame = primaryWindow?.frame {
            let displays = system.activeDisplays()
            if Geometry.isSubstantiallyOnScreen(targetFrame, in: displays) {
                system.moveCursor(to: targetFrame.center)
            }
        }

        logger.log(
            bundleID: bundleID,
            message: "action=open status=ok pid=\(app.pid) windowAppeared=\(windowAppeared) verified=\(verified)"
        )

        return OverlayActionResult(
            action: "open",
            bundleID: bundleID,
            pid: app.pid,
            windowsAffected: windows.count,
            verified: verified
        )
    }

    private func showRunningApp(
        _ app: RunningAppSnapshot,
        bundleID: String,
        options: OverlayOptions
    ) throws -> OverlayActionResult {
        let displays = system.activeDisplays()
        var actionLabel = "show"
        var restoredCount = 0

        // 1. Unhide if natively hidden.
        if app.isHidden {
            actionLabel = "unhide"
            system.setHidden(false, forPID: app.pid)
            waitUntil(timeoutMs: 180, stepMs: 15) {
                if let refreshed = system.runningApp(pid: app.pid), !refreshed.isHidden {
                    return true
                }
                return hasVisibleOnScreenWindow(pid: app.pid, displays: displays)
            }
        }

        var windows = system.windows(forPID: app.pid)
        var manageable = windows.filter(\.isManageable)

        // 2. Restore from saved stash state if windows are stashed off-screen.
        if let saved = stateStore.load(bundleID: bundleID) {
            let currentlyVisible = manageable.filter {
                !$0.isMinimized && Geometry.isSubstantiallyOnScreen($0.frame, in: displays)
            }

            if currentlyVisible.isEmpty && !manageable.isEmpty {
                restoredCount = restoreSavedWindows(
                    saved: saved,
                    currentWindows: manageable,
                    pid: app.pid,
                    displays: displays
                )
                actionLabel = "restore"
            } else {
                logger.log(bundleID: bundleID, message: "event=reconcile action=drop-stale-state")
            }
            stateStore.remove(bundleID: bundleID)
            windows = system.windows(forPID: app.pid)
            manageable = windows.filter(\.isManageable)
        }

        // 3. Unminimize if all manageable windows are minimized.
        let nonMinimized = manageable.filter { !$0.isMinimized }
        if nonMinimized.isEmpty, let firstMinimized = manageable.first(where: \.isMinimized) {
            system.setWindowMinimized(
                pid: app.pid,
                windowIndex: firstMinimized.index,
                windowID: firstMinimized.windowID,
                minimized: false
            )
            actionLabel = "unminimize"
            sleeper.sleep(milliseconds: 50)
            windows = system.windows(forPID: app.pid)
            manageable = windows.filter(\.isManageable)
        }

        // 4. Recover orphan off-screen windows (stashed without a state file).
        let activeWindows = manageable.filter { !$0.isMinimized }
        if !activeWindows.isEmpty && activeWindows.allSatisfy({ !Geometry.isSubstantiallyOnScreen($0.frame, in: displays) }) {
            let targetDisplay: DisplayInfo
            if let cursor = system.cursorLocation() {
                targetDisplay = Geometry.display(containing: cursor, in: displays)
            } else {
                targetDisplay = Geometry.primaryDisplay(from: displays)
            }

            for win in activeWindows {
                let origin = Geometry.centeredOrigin(for: win.frame.size, on: targetDisplay)
                system.setWindowFrame(
                    pid: app.pid,
                    windowIndex: win.index,
                    windowID: win.windowID,
                    origin: origin,
                    size: nil
                )
            }
            actionLabel = "recover"
            windows = system.windows(forPID: app.pid)
            manageable = windows.filter(\.isManageable)
        }

        // 5. If the running app has 0 open windows (e.g., closed with Cmd+W), reopen it.
        if manageable.filter({ !$0.isMinimized }).isEmpty {
            if system.openApplication(bundleID: bundleID) {
                actionLabel = "reopen"
                waitUntil(timeoutMs: 1500, stepMs: 50) {
                    !system.windows(forPID: app.pid).filter { $0.isManageable && !$0.isMinimized }.isEmpty
                }
                windows = system.windows(forPID: app.pid)
                manageable = windows.filter(\.isManageable)
            }
        }

        let primaryWindow = manageable.first(where: { !$0.isMinimized }) ?? manageable.first
        let verified = activateAndVerify(
            app: app,
            raiseWindowID: primaryWindow?.windowID,
            options: options
        )

        // Re-read window frame after activation for accurate cursor warp.
        if options.warpCursor {
            let latestWindows = system.windows(forPID: app.pid).filter { $0.isManageable && !$0.isMinimized }
            let warpTarget = latestWindows.first(where: { $0.windowID == primaryWindow?.windowID }) ?? latestWindows.first
            if let frame = warpTarget?.frame, Geometry.isSubstantiallyOnScreen(frame, in: displays) {
                system.moveCursor(to: frame.center)
            }
        }

        let count = restoredCount > 0 ? restoredCount : manageable.count
        logger.log(
            bundleID: bundleID,
            message: "action=\(actionLabel) status=ok pid=\(app.pid) windows=\(count) verified=\(verified)"
        )

        return OverlayActionResult(
            action: actionLabel,
            bundleID: bundleID,
            pid: app.pid,
            windowsAffected: count,
            verified: verified
        )
    }

    // MARK: - Hide & Stash

    private func hideRunningApp(
        _ app: RunningAppSnapshot,
        bundleID: String,
        options: OverlayOptions
    ) throws -> OverlayActionResult {
        let displays = system.activeDisplays()
        let wasFrontmost = isAppFrontmost(app)
        let below = wasFrontmost ? findAppBelow(targetPID: app.pid, displays: displays) : nil

        if wasFrontmost {
            if let below {
                logger.log(
                    bundleID: bundleID,
                    message: "action=focus-below candidate=\(below.bundleID) pid=\(below.pid)"
                )
            } else {
                logger.log(bundleID: bundleID, message: "action=focus-below candidate=none")
            }
        }

        // Primary strategy: Native hide (verified via CGWindowList).
        if options.strategy == .auto || options.strategy == .hide {
            let hideCalled = system.setHidden(true, forPID: app.pid)
            let hidOnScreen = waitUntil(timeoutMs: options.hideVerifyTimeoutMs, stepMs: 15) {
                !hasVisibleOnScreenWindow(pid: app.pid, displays: displays)
            }

            if hideCalled && hidOnScreen {
                stateStore.remove(bundleID: bundleID)

                // Only hand focus to `below` if this app was frontmost and somehow remained frontmost.
                var focusedBelow: String?
                if wasFrontmost, let front = system.frontmostApp(), front.pid == app.pid, let below {
                    system.activate(pid: below.pid, raiseWindowID: nil)
                    focusedBelow = below.bundleID
                } else if let front = system.frontmostApp(), front.pid != app.pid {
                    focusedBelow = front.bundleID
                }

                logger.log(
                    bundleID: bundleID,
                    message: "action=hide strategy=hide status=ok pid=\(app.pid) wasFrontmost=\(wasFrontmost) focusedBelow=\(focusedBelow ?? "none")"
                )

                return OverlayActionResult(
                    action: "hide",
                    bundleID: bundleID,
                    pid: app.pid,
                    strategyUsed: "hide",
                    windowsAffected: 1,
                    focusedBelowBundleID: focusedBelow,
                    verified: true
                )
            }

            if options.strategy == .hide {
                logger.log(
                    bundleID: bundleID,
                    message: "action=hide strategy=hide status=unverified pid=\(app.pid)"
                )
                return OverlayActionResult(
                    action: "hide",
                    bundleID: bundleID,
                    pid: app.pid,
                    strategyUsed: "hide",
                    windowsAffected: 0,
                    verified: false,
                    details: "native-hide-did-not-remove-onscreen-windows"
                )
            }

            // Native hide didn't remove the windows (e.g. Chromium/Helium PWA shim).
            // Clear the hidden flag before falling back to off-screen stash so the app isn't in limbo.
            logger.log(
                bundleID: bundleID,
                message: "action=hide-fallback reason=windows-still-onscreen pid=\(app.pid)"
            )
            system.setHidden(false, forPID: app.pid)
            sleeper.sleep(milliseconds: 20)
        }

        return try stashRunningApp(
            app,
            bundleID: bundleID,
            below: below,
            displays: displays
        )
    }

    private func stashRunningApp(
        _ app: RunningAppSnapshot,
        bundleID: String,
        below: RunningAppSnapshot?,
        displays: [DisplayInfo]
    ) throws -> OverlayActionResult {
        let windows = system.windows(forPID: app.pid)
        let candidates = windows.filter {
            $0.isManageable && !$0.isMinimized && Geometry.isSubstantiallyOnScreen($0.frame, in: displays)
        }

        let toStash = candidates.isEmpty ? windows.filter { $0.isManageable && !$0.isMinimized } : candidates
        guard !toStash.isEmpty else {
            logger.log(bundleID: bundleID, message: "action=stash status=no-windows")
            throw OverlayError.noWindows(bundleID: bundleID)
        }

        var savedFrames: [SavedWindowFrame] = []
        for win in toStash {
            let stashedOrigin = Geometry.stashOrigin(for: win.frame, in: displays)
            savedFrames.append(
                SavedWindowFrame(
                    windowID: win.windowID,
                    title: win.title,
                    index: win.index,
                    frame: win.frame,
                    stashedOrigin: stashedOrigin
                )
            )
        }

        let state = StashedOverlayState(
            bundleID: bundleID,
            pid: app.pid,
            windows: savedFrames
        )
        try stateStore.save(state, bundleID: bundleID)

        for entry in savedFrames {
            system.setWindowFrame(
                pid: app.pid,
                windowIndex: entry.index,
                windowID: entry.windowID,
                origin: entry.stashedOrigin,
                size: nil
            )
        }

        var focusedBelow: String?
        if let below {
            system.activate(pid: below.pid, raiseWindowID: nil)
            focusedBelow = below.bundleID
            logger.log(
                bundleID: bundleID,
                message: "action=focus-below status=ok bundle=\(below.bundleID) pid=\(below.pid)"
            )
        } else {
            logger.log(bundleID: bundleID, message: "action=focus-below status=skipped")
        }

        let verified = waitUntil(timeoutMs: 120, stepMs: 15) {
            !hasVisibleOnScreenWindow(pid: app.pid, displays: displays)
        }

        logger.log(
            bundleID: bundleID,
            message: "action=stash strategy=stash status=ok windows=\(savedFrames.count) verified=\(verified)"
        )

        return OverlayActionResult(
            action: "stash",
            bundleID: bundleID,
            pid: app.pid,
            strategyUsed: "stash",
            windowsAffected: savedFrames.count,
            focusedBelowBundleID: focusedBelow,
            verified: verified
        )
    }

    // MARK: - Helpers

    private func restoreSavedWindows(
        saved: StashedOverlayState,
        currentWindows: [WindowSnapshot],
        pid: Int32,
        displays: [DisplayInfo]
    ) -> Int {
        var usedIndices = Set<Int>()
        var restored = 0

        for entry in saved.windows {
            let matched: WindowSnapshot?

            // 1. Exact CGWindowID match (most reliable).
            if let savedID = entry.windowID,
               let byID = currentWindows.first(where: { $0.windowID == savedID && !usedIndices.contains($0.index) })
            {
                matched = byID
            }
            // 2. Title match fallback.
            else if let savedTitle = entry.title, !savedTitle.isEmpty,
                    let byTitle = currentWindows.first(where: { $0.title == savedTitle && !usedIndices.contains($0.index) })
            {
                matched = byTitle
            }
            // 3. Index fallback.
            else if let byIndex = currentWindows.first(where: { $0.index == entry.index && !usedIndices.contains($0.index) }) {
                matched = byIndex
            } else if let firstUnused = currentWindows.first(where: { !usedIndices.contains($0.index) }) {
                matched = firstUnused
            } else {
                matched = nil
            }

            guard let target = matched else { continue }
            usedIndices.insert(target.index)

            let safeFrame = Geometry.clampedFrame(entry.frame, in: displays)

            // Position -> Size -> Position avoids macOS AX multi-display clamping quirks.
            system.setWindowFrame(
                pid: pid,
                windowIndex: target.index,
                windowID: target.windowID,
                origin: safeFrame.origin,
                size: nil
            )
            system.setWindowFrame(
                pid: pid,
                windowIndex: target.index,
                windowID: target.windowID,
                origin: nil,
                size: safeFrame.size
            )
            system.setWindowFrame(
                pid: pid,
                windowIndex: target.index,
                windowID: target.windowID,
                origin: safeFrame.origin,
                size: nil
            )
            restored += 1
        }

        return restored
    }

    private func findAppBelow(targetPID: Int32, displays: [DisplayInfo]) -> RunningAppSnapshot? {
        let onScreen = system.onScreenWindows()

        for window in onScreen {
            if window.ownerPID == targetPID { continue }
            if window.layer != 0 { continue }
            if window.bounds.width <= 1 || window.bounds.height <= 1 { continue }
            if window.alpha <= 0.01 { continue }

            // Skip windows that are stashed off-screen (e.g. another stashed overlay app).
            if !Geometry.isSubstantiallyOnScreen(window.bounds, in: displays) { continue }

            guard let candidate = system.runningApp(pid: window.ownerPID) else { continue }
            if !candidate.isRegularFocusable { continue }

            return candidate
        }

        return nil
    }

    private func hasVisibleOnScreenWindow(pid: Int32, displays: [DisplayInfo]) -> Bool {
        let onScreen = system.onScreenWindows()
        return onScreen.contains { window in
            window.ownerPID == pid
                && window.layer == 0
                && window.bounds.width > 1
                && window.bounds.height > 1
                && window.alpha > 0.01
                && Geometry.isSubstantiallyOnScreen(window.bounds, in: displays)
        }
    }

    private func activateAndVerify(
        app: RunningAppSnapshot,
        raiseWindowID: UInt32?,
        options: OverlayOptions
    ) -> Bool {
        system.activate(pid: app.pid, raiseWindowID: raiseWindowID)
        return waitUntil(timeoutMs: options.activateVerifyTimeoutMs, stepMs: 15) {
            system.frontmostApp()?.pid == app.pid
        }
    }

    private func isAppFrontmost(_ app: RunningAppSnapshot) -> Bool {
        if app.isFrontmost { return true }
        return system.frontmostApp()?.pid == app.pid
    }

    private func selectPrimaryApp(from apps: [RunningAppSnapshot]) -> RunningAppSnapshot? {
        let alive = apps.filter { !$0.isTerminated }
        if alive.count <= 1 { return alive.first }

        // Prefer the instance that actually owns windows or is frontmost.
        if let front = alive.first(where: \.isFrontmost) { return front }
        if let withWindows = alive.first(where: { !system.windows(forPID: $0.pid).isEmpty }) {
            return withWindows
        }
        return alive.first
    }

    @discardableResult
    private func waitUntil(timeoutMs: Int, stepMs: Int, condition: () -> Bool) -> Bool {
        if condition() { return true }
        let steps = max(1, timeoutMs / max(1, stepMs))
        for _ in 0..<steps {
            sleeper.sleep(milliseconds: stepMs)
            if condition() { return true }
        }
        return false
    }
}
