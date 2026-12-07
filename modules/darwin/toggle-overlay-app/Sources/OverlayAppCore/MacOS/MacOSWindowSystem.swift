import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

public final class RunLoopSleeper: Sleeper, Sendable {
    public init() {}

    public func sleep(milliseconds: Int) {
        guard milliseconds > 0 else { return }
        let until = Date(timeIntervalSinceNow: Double(milliseconds) / 1000.0)
        // Pumping the current RunLoop allows AppKit/NSWorkspace notifications to deliver.
        RunLoop.current.run(mode: .default, before: until)
        let remaining = until.timeIntervalSinceNow
        if remaining > 0 {
            Thread.sleep(forTimeInterval: remaining)
        }
    }
}

public final class MacOSWindowSystem: WindowSystem, @unchecked Sendable {
    public init() {}

    public func isAccessibilityTrusted() -> Bool {
        AccessibilityAPI.isTrusted()
    }

    public func activeDisplays() -> [DisplayInfo] {
        CGWindowInspector.activeDisplays()
    }

    public func cursorLocation() -> Point? {
        CGWindowInspector.cursorLocation()
    }

    public func runningApps(bundleID: String) -> [RunningAppSnapshot] {
        let frontPID = liveFrontmostPID()
        return NSRunningApplication
            .runningApplications(withBundleIdentifier: bundleID)
            .map { snapshot(for: $0, frontmostPID: frontPID) }
    }

    public func runningApp(pid: Int32) -> RunningAppSnapshot? {
        guard let app = NSRunningApplication(processIdentifier: pid) else { return nil }
        return snapshot(for: app, frontmostPID: liveFrontmostPID())
    }

    public func frontmostApp() -> RunningAppSnapshot? {
        if let axPID = AccessibilityAPI.focusedApplicationPID(),
           let app = NSRunningApplication(processIdentifier: axPID)
        {
            return snapshot(for: app, frontmostPID: axPID)
        }
        guard let front = NSWorkspace.shared.frontmostApplication else { return nil }
        return snapshot(for: front, frontmostPID: front.processIdentifier)
    }

    public func windows(forPID pid: Int32) -> [WindowSnapshot] {
        let axWindows = AccessibilityAPI.copyWindows(forPID: pid)
        let onScreenIDs = Set(
            CGWindowInspector.onScreenWindows()
                .filter { $0.ownerPID == pid && $0.layer == 0 && $0.alpha > 0.01 }
                .map(\.windowID)
        )

        var snapshots: [WindowSnapshot] = []
        snapshots.reserveCapacity(axWindows.count)

        for (index, element) in axWindows.enumerated() {
            guard let frame = AccessibilityAPI.copyFrame(of: element) else { continue }
            let wid = AccessibilityAPI.windowID(for: element)
            let title = AccessibilityAPI.copyString(element, attribute: kAXTitleAttribute)
            let minimized = AccessibilityAPI.copyBool(element, attribute: kAXMinimizedAttribute) ?? false
            let role = AccessibilityAPI.copyString(element, attribute: kAXRoleAttribute)
            let subrole = AccessibilityAPI.copyString(element, attribute: kAXSubroleAttribute)

            let isWindowRole = (role == nil || role == kAXWindowRole)
            let isStandardSubrole = (
                subrole == nil
                    || subrole == kAXStandardWindowSubrole
                    || subrole == kAXDialogSubrole
            )

            let isOnScreen: Bool
            if let wid {
                isOnScreen = onScreenIDs.contains(wid)
            } else {
                isOnScreen = !minimized
            }

            snapshots.append(
                WindowSnapshot(
                    index: index,
                    windowID: wid,
                    title: title,
                    frame: frame,
                    isMinimized: minimized,
                    isStandard: isWindowRole && isStandardSubrole,
                    isOnScreen: isOnScreen
                )
            )
        }

        return snapshots
    }

    public func onScreenWindows() -> [OnScreenWindowInfo] {
        CGWindowInspector.onScreenWindows()
    }

    @discardableResult
    public func setHidden(_ hidden: Bool, forPID pid: Int32) -> Bool {
        let axApp = AXUIElementCreateApplication(pid)
        let axOK = AccessibilityAPI.setBool(hidden, attribute: kAXHiddenAttribute, on: axApp)

        if let app = NSRunningApplication(processIdentifier: pid) {
            if hidden {
                _ = app.hide()
            } else {
                _ = app.unhide()
            }
        }

        return axOK
    }

    @discardableResult
    public func activate(pid: Int32, raiseWindowID: UInt32?) -> Bool {
        let axApp = AXUIElementCreateApplication(pid)

        // Ensure app is unhidden before raising.
        if AccessibilityAPI.copyBool(axApp, attribute: kAXHiddenAttribute) == true {
            AccessibilityAPI.setBool(false, attribute: kAXHiddenAttribute, on: axApp)
        }

        // Raise target window via Accessibility first.
        let axWindows = AccessibilityAPI.copyWindows(forPID: pid)
        let targetWindow: AXUIElement?
        if let raiseWindowID {
            targetWindow = axWindows.first { AccessibilityAPI.windowID(for: $0) == raiseWindowID } ?? axWindows.first
        } else {
            targetWindow = axWindows.first
        }

        if let targetWindow {
            AccessibilityAPI.setBool(true, attribute: kAXMainAttribute, on: targetWindow)
            AccessibilityAPI.performAction(kAXRaiseAction, on: targetWindow)
        }

        // Set frontmost via AX AND activate via AppKit (no deprecated flags).
        let axFrontOK = AccessibilityAPI.setBool(true, attribute: kAXFrontmostAttribute, on: axApp)
        var appActivateOK = false
        if let app = NSRunningApplication(processIdentifier: pid) {
            _ = app.unhide()
            appActivateOK = app.activate(options: [.activateAllWindows])
        }

        return axFrontOK || appActivateOK
    }

    @discardableResult
    public func setWindowFrame(
        pid: Int32,
        windowIndex: Int,
        windowID: UInt32?,
        origin: Point?,
        size: Size?
    ) -> Bool {
        guard let element = resolveWindowElement(pid: pid, windowIndex: windowIndex, windowID: windowID) else {
            return false
        }

        var ok = true
        if let size {
            ok = AccessibilityAPI.setSize(size, of: element) && ok
        }
        if let origin {
            ok = AccessibilityAPI.setOrigin(origin, of: element) && ok
        }
        return ok
    }

    @discardableResult
    public func setWindowMinimized(
        pid: Int32,
        windowIndex: Int,
        windowID: UInt32?,
        minimized: Bool
    ) -> Bool {
        guard let element = resolveWindowElement(pid: pid, windowIndex: windowIndex, windowID: windowID) else {
            return false
        }
        return AccessibilityAPI.setBool(minimized, attribute: kAXMinimizedAttribute, on: element)
    }

    public func moveCursor(to point: Point) {
        CursorController.warp(to: point)
    }

    @discardableResult
    public func openApplication(bundleID: String) -> Bool {
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            return false
        }

        let config = NSWorkspace.OpenConfiguration()
        config.activates = true

        let semaphore = DispatchSemaphore(value: 0)
        final class OpenBox: @unchecked Sendable {
            var succeeded = false
        }
        let box = OpenBox()

        NSWorkspace.shared.openApplication(at: appURL, configuration: config) { app, error in
            box.succeeded = (app != nil && error == nil)
            semaphore.signal()
        }

        // Wait up to 3s for LaunchServices to acknowledge the open request.
        let result = semaphore.wait(timeout: .now() + 3.0)
        if result == .timedOut {
            return true // Launch may still be in progress; caller polls for process/window.
        }
        return box.succeeded
    }

    // MARK: - Private Helpers

    private func liveFrontmostPID() -> Int32? {
        if let axPID = AccessibilityAPI.focusedApplicationPID() {
            return axPID
        }
        return NSWorkspace.shared.frontmostApplication?.processIdentifier
    }

    private func snapshot(for app: NSRunningApplication, frontmostPID: Int32?) -> RunningAppSnapshot {
        let pid = app.processIdentifier
        let axApp = AXUIElementCreateApplication(pid)

        // Prefer live Accessibility attributes over cached NSRunningApplication KVO properties.
        let axHidden = AccessibilityAPI.copyBool(axApp, attribute: kAXHiddenAttribute)
        let axFront = AccessibilityAPI.copyBool(axApp, attribute: kAXFrontmostAttribute)

        let isHidden = axHidden ?? app.isHidden
        let isFrontmost = axFront ?? (frontmostPID == pid) || app.isActive

        return RunningAppSnapshot(
            pid: pid,
            bundleID: app.bundleIdentifier ?? "",
            isHidden: isHidden,
            isFrontmost: isFrontmost,
            isRegular: app.activationPolicy == .regular,
            isTerminated: app.isTerminated
        )
    }

    private func resolveWindowElement(
        pid: Int32,
        windowIndex: Int,
        windowID: UInt32?
    ) -> AXUIElement? {
        let axWindows = AccessibilityAPI.copyWindows(forPID: pid)
        if let windowID,
           let matched = axWindows.first(where: { AccessibilityAPI.windowID(for: $0) == windowID })
        {
            return matched
        }
        guard windowIndex >= 0, windowIndex < axWindows.count else {
            return nil
        }
        return axWindows[windowIndex]
    }
}
