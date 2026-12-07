import Foundation

public final class FileStateStore: StateRepository, @unchecked Sendable {
    public let directoryPath: String
    private let fileManager = FileManager.default

    public init(directoryPath: String = defaultTempDirectory()) {
        self.directoryPath = directoryPath
    }

    public func stateFilePath(for bundleID: String) -> String {
        (directoryPath as NSString).appendingPathComponent(
            "toggle-overlay-app.\(safeBundleFileName(bundleID)).json"
        )
    }

    public func legacyFramesPath(for bundleID: String) -> String {
        (directoryPath as NSString).appendingPathComponent(
            "toggle-overlay-app.\(safeBundleFileName(bundleID)).frames"
        )
    }

    public func load(bundleID: String) -> StashedOverlayState? {
        let jsonPath = stateFilePath(for: bundleID)
        if let data = fileManager.contents(atPath: jsonPath) {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            if let state = try? decoder.decode(StashedOverlayState.self, from: data) {
                return state
            }
        }

        // Seamless migration from legacy Objective-C `.frames` files.
        let legacyPath = legacyFramesPath(for: bundleID)
        if let contents = try? String(contentsOfFile: legacyPath, encoding: .utf8) {
            let frames = parseLegacyFrames(contents)
            if !frames.isEmpty {
                return StashedOverlayState(
                    version: 1,
                    bundleID: bundleID,
                    pid: 0,
                    savedAt: Date.distantPast,
                    windows: frames
                )
            }
        }

        return nil
    }

    public func save(_ state: StashedOverlayState, bundleID: String) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        let data: Data
        do {
            data = try encoder.encode(state)
        } catch {
            throw OverlayError.stateWriteFailed(error.localizedDescription)
        }

        let targetURL = URL(fileURLWithPath: stateFilePath(for: bundleID))
        do {
            try fileManager.createDirectory(
                at: URL(fileURLWithPath: directoryPath),
                withIntermediateDirectories: true
            )
            try data.write(to: targetURL, options: .atomic)
        } catch {
            throw OverlayError.stateWriteFailed(error.localizedDescription)
        }

        // Remove any legacy `.frames` file now that JSON state is authoritative.
        let legacyPath = legacyFramesPath(for: bundleID)
        if fileManager.fileExists(atPath: legacyPath) {
            try? fileManager.removeItem(atPath: legacyPath)
        }
    }

    public func remove(bundleID: String) {
        let jsonPath = stateFilePath(for: bundleID)
        if fileManager.fileExists(atPath: jsonPath) {
            try? fileManager.removeItem(atPath: jsonPath)
        }
        let legacyPath = legacyFramesPath(for: bundleID)
        if fileManager.fileExists(atPath: legacyPath) {
            try? fileManager.removeItem(atPath: legacyPath)
        }
    }

    public func listSavedBundles() -> [String] {
        guard let entries = try? fileManager.contentsOfDirectory(atPath: directoryPath) else {
            return []
        }

        var bundles: [String] = []
        for entry in entries {
            guard entry.hasPrefix("toggle-overlay-app.") else { continue }
            if entry.hasSuffix(".json") {
                let fullPath = (directoryPath as NSString).appendingPathComponent(entry)
                if let data = fileManager.contents(atPath: fullPath) {
                    let decoder = JSONDecoder()
                    decoder.dateDecodingStrategy = .iso8601
                    if let state = try? decoder.decode(StashedOverlayState.self, from: data) {
                        bundles.append(state.bundleID)
                        continue
                    }
                }
                bundles.append(entry)
            } else if entry.hasSuffix(".frames") {
                bundles.append(entry)
            }
        }
        return bundles.sorted()
    }

    private func parseLegacyFrames(_ contents: String) -> [SavedWindowFrame] {
        var result: [SavedWindowFrame] = []
        for rawLine in contents.split(whereSeparator: \.isNewline) {
            let parts = rawLine.split(whereSeparator: \.isWhitespace)
            guard parts.count == 5,
                  let idx = Int(parts[0]),
                  let x = Double(parts[1]),
                  let y = Double(parts[2]),
                  let w = Double(parts[3]),
                  let h = Double(parts[4])
            else {
                continue
            }
            let frame = Rect(x: x, y: y, width: w, height: h)
            result.append(
                SavedWindowFrame(
                    windowID: nil,
                    title: nil,
                    index: idx,
                    frame: frame,
                    stashedOrigin: Point(x: x, y: y)
                )
            )
        }
        return result
    }
}
