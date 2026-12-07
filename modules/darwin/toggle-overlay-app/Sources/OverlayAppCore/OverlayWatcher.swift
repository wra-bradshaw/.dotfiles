import AppKit
import Foundation

/// Pure policy deciding which watched overlay apps should auto-hide when another app activates.
public enum FocusLossPolicy {
    public static func bundlesToAutoHide(
        watchedBundles: [String],
        activatedApp: RunningAppSnapshot?,
        statusProvider: (String) -> OverlayStatus
    ) -> [String] {
        // Ignore non-regular activations (Spotlight, Raycast, 1Password autofill, Touch ID, menu popovers).
        guard let activated = activatedApp, activated.isRegularFocusable else {
            return []
        }

        var targets: [String] = []
        for bundleID in watchedBundles where bundleID != activated.bundleID {
            let status = statusProvider(bundleID)
            if status.isRunning && !status.isHidden && status.visibleWindowCount > 0 {
                targets.append(bundleID)
            }
        }
        return targets
    }
}

/// Event-driven watcher that auto-hides watched overlay apps whenever focus moves away
/// to another regular application (clicking away, window manager focus change, or opening another overlay).
public final class MacOSFocusWatcher: @unchecked Sendable {
    private let watchedBundles: [String]
    private let controller: OverlayController
    private let system: WindowSystem
    private let logger: OverlayLogger
    private let options: OverlayOptions
    private let debounceMs: Int

    private var pendingWork: DispatchWorkItem?
    private var observer: NSObjectProtocol?

    public init(
        watchedBundles: [String],
        controller: OverlayController,
        system: WindowSystem,
        logger: OverlayLogger,
        options: OverlayOptions = OverlayOptions(),
        debounceMs: Int = 120
    ) {
        self.watchedBundles = watchedBundles
        self.controller = controller
        self.system = system
        self.logger = logger
        self.options = options
        self.debounceMs = max(0, debounceMs)
    }

    public func runForever() {
        logger.log(
            bundleID: "*",
            message: "event=watch-started bundles=\(watchedBundles.joined(separator: ",")) debounceMs=\(debounceMs) strategy=\(options.strategy.rawValue) trusted=\(system.isAccessibilityTrusted())"
        )

        let center = NSWorkspace.shared.notificationCenter
        observer = center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self else { return }
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            self.handleActivation(app)
        }

        // Keep the main RunLoop alive to receive NSWorkspace notifications.
        RunLoop.main.run()
    }

    private func handleActivation(_ app: NSRunningApplication?) {
        guard let app, app.activationPolicy == .regular else {
            return
        }

        let activatedBundle = app.bundleIdentifier ?? ""
        pendingWork?.cancel()

        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.reconcileAfterFocusChange(expectedActivatedBundle: activatedBundle)
        }
        pendingWork = work

        if debounceMs == 0 {
            work.perform()
        } else {
            DispatchQueue.main.asyncAfter(
                deadline: .now() + .milliseconds(debounceMs),
                execute: work
            )
        }
    }

    private func reconcileAfterFocusChange(expectedActivatedBundle: String) {
        // Re-verify live frontmost app after debounce to avoid hiding during transient switches or launches.
        guard let currentFront = system.frontmostApp(), currentFront.isRegularFocusable else {
            return
        }

        let targets = FocusLossPolicy.bundlesToAutoHide(
            watchedBundles: watchedBundles,
            activatedApp: currentFront,
            statusProvider: { controller.status(bundleID: $0) }
        )

        for bundleID in targets {
            do {
                let result = try controller.execute(command: .hide, bundleID: bundleID, options: options)
                logger.log(
                    bundleID: bundleID,
                    message: "event=auto-hide-on-blur trigger=\(currentFront.bundleID) expected=\(expectedActivatedBundle) action=\(result.action) strategy=\(result.strategyUsed ?? "none") verified=\(result.verified)"
                )
            } catch {
                logger.log(
                    bundleID: bundleID,
                    message: "event=auto-hide-on-blur status=error trigger=\(currentFront.bundleID) error=\(error.localizedDescription)"
                )
            }
        }
    }
}
