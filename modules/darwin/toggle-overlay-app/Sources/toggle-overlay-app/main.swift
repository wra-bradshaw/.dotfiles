import Foundation
import OverlayAppCore

private enum ParsedInvocation {
    case help
    case doctor(json: Bool)
    case watch(
        bundleIDs: [String],
        options: OverlayOptions,
        debounceMs: Int,
        verbose: Bool
    )
    case action(
        command: OverlayCommand,
        bundleID: String,
        options: OverlayOptions,
        json: Bool,
        verbose: Bool
    )
}

private func usageText() -> String {
    """
    usage:
      toggle-overlay-app <bundle-id> [options]
      toggle-overlay-app <toggle|show|hide|status> <bundle-id> [options]
      toggle-overlay-app watch <bundle-id>... [options]
      toggle-overlay-app doctor [--json]

    options:
      --strategy <auto|hide|stash>  Hide strategy (default: auto)
      --debounce-ms <ms>            Focus-loss debounce for watch mode (default: 120)
      --no-warp                     Do not warp cursor to revealed window
      --json                        Emit machine-readable JSON output
      --verbose                     Mirror structured logs to stderr
      -h, --help                    Show this help message
    """
}

private struct CLIParseError: Error {
    let message: String
}

private func parseArguments(_ args: [String]) -> Result<ParsedInvocation, CLIParseError> {
    var positional: [String] = []
    var strategy: HideStrategy = .auto
    var debounceMs = 120
    var warpCursor = true
    var jsonOutput = false
    var verbose = false

    var i = 1
    while i < args.count {
        let arg = args[i]
        switch arg {
        case "-h", "--help":
            return .success(.help)
        case "--json":
            jsonOutput = true
        case "--verbose", "-v":
            verbose = true
        case "--no-warp":
            warpCursor = false
        case "--debounce-ms":
            i += 1
            guard i < args.count, let parsed = Int(args[i]), parsed >= 0 else {
                return .failure(CLIParseError(message: "invalid value for --debounce-ms"))
            }
            debounceMs = parsed
        case "--strategy":
            i += 1
            guard i < args.count else {
                return .failure(CLIParseError(message: "missing value for --strategy (expected auto, hide, or stash)"))
            }
            guard let parsed = HideStrategy(rawValue: args[i]) else {
                return .failure(CLIParseError(message: "invalid --strategy '\(args[i])' (expected auto, hide, or stash)"))
            }
            strategy = parsed
        default:
            if arg.hasPrefix("-") {
                return .failure(CLIParseError(message: "unknown option '\(arg)'"))
            }
            positional.append(arg)
        }
        i += 1
    }

    guard !positional.isEmpty else {
        return .failure(CLIParseError(message: "missing bundle-id or command"))
    }

    if positional[0] == "doctor" {
        return .success(.doctor(json: jsonOutput))
    }

    if positional[0] == "watch" {
        let bundles = Array(positional.dropFirst())
        guard !bundles.isEmpty else {
            return .failure(CLIParseError(message: "watch requires at least one bundle-id"))
        }
        let options = OverlayOptions(strategy: strategy, warpCursor: false)
        return .success(
            .watch(
                bundleIDs: bundles,
                options: options,
                debounceMs: debounceMs,
                verbose: verbose
            )
        )
    }

    let command: OverlayCommand
    let bundleID: String

    if let parsedCmd = OverlayCommand(rawValue: positional[0]), positional.count >= 2 {
        command = parsedCmd
        bundleID = positional[1]
    } else if positional.count == 1 {
        // Backward-compatible form: `toggle-overlay-app <bundle-id>`
        command = .toggle
        bundleID = positional[0]
    } else {
        return .failure(CLIParseError(message: "unexpected arguments: \(positional.joined(separator: " "))"))
    }

    let options = OverlayOptions(strategy: strategy, warpCursor: warpCursor)
    return .success(
        .action(
            command: command,
            bundleID: bundleID,
            options: options,
            json: jsonOutput,
            verbose: verbose
        )
    )
}

private func printJSON<T: Encodable>(_ value: T) {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    encoder.dateEncodingStrategy = .iso8601
    if let data = try? encoder.encode(value), let text = String(data: data, encoding: .utf8) {
        print(text)
    }
}

private func run() -> Int32 {
    switch parseArguments(CommandLine.arguments) {
    case .failure(let err):
        FileHandle.standardError.write(Data("error: \(err.message)\n\(usageText())\n".utf8))
        return 64

    case .success(.help):
        print(usageText())
        return 0

    case .success(.doctor(let json)):
        let controller = OverlayController(
            system: MacOSWindowSystem(),
            stateStore: FileStateStore(),
            lockManager: FileLockManager(),
            sleeper: RunLoopSleeper(),
            logger: FileOverlayLogger()
        )
        let report = controller.doctor()
        if json {
            printJSON(report)
        } else {
            print("accessibility_trusted=\(report.accessibilityTrusted)")
            print("displays=\(report.displays.count)")
            for display in report.displays {
                let b = display.bounds
                print("display id=\(display.id) main=\(display.isMain) bounds=\(Int(b.x)),\(Int(b.y)),\(Int(b.width))x\(Int(b.height))")
            }
            print("state_dir=\(report.stateDirectory)")
            print("saved_bundles=\(report.savedBundles.joined(separator: ","))")
            print("log_path=\(report.logPath)")
        }
        return report.accessibilityTrusted ? 0 : 77

    case .success(.watch(let bundleIDs, let options, let debounceMs, let verbose)):
        let system = MacOSWindowSystem()
        let logger = FileOverlayLogger(verboseToStderr: verbose)
        let controller = OverlayController(
            system: system,
            stateStore: FileStateStore(),
            lockManager: FileLockManager(),
            sleeper: RunLoopSleeper(),
            logger: logger
        )
        let watcher = MacOSFocusWatcher(
            watchedBundles: bundleIDs,
            controller: controller,
            system: system,
            logger: logger,
            options: options,
            debounceMs: debounceMs
        )
        watcher.runForever()
        return 0

    case .success(.action(let command, let bundleID, let options, let json, let verbose)):
        let controller = OverlayController(
            system: MacOSWindowSystem(),
            stateStore: FileStateStore(),
            lockManager: FileLockManager(),
            sleeper: RunLoopSleeper(),
            logger: FileOverlayLogger(verboseToStderr: verbose)
        )

        if command == .status {
            let current = controller.status(bundleID: bundleID)
            if json {
                printJSON(current)
            } else {
                print(
                    "bundle=\(current.bundleID) running=\(current.isRunning) pid=\(current.pid.map(String.init) ?? "none") hidden=\(current.isHidden) frontmost=\(current.isFrontmost) stashed=\(current.isStashed) saved_state=\(current.hasSavedState) visible_windows=\(current.visibleWindowCount)"
                )
            }
            return 0
        }

        do {
            let result = try controller.execute(command: command, bundleID: bundleID, options: options)
            if json {
                printJSON(result)
            } else {
                print("action=\(result.action)")
            }
            return 0
        } catch let error as OverlayError {
            FileHandle.standardError.write(Data("error: \(error.localizedDescription)\n".utf8))
            return error.exitCode
        } catch {
            FileHandle.standardError.write(Data("error: \(error.localizedDescription)\n".utf8))
            return 1
        }
    }
}

exit(run())
