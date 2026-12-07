import Foundation

public final class FileOverlayLogger: OverlayLogger, @unchecked Sendable {
    public let logPath: String
    private let maxBytes: UInt64
    private let verboseToStderr: Bool
    private let fileManager = FileManager.default

    public init(
        directoryPath: String = defaultTempDirectory(),
        maxBytes: UInt64 = 512 * 1024,
        verboseToStderr: Bool = false
    ) {
        self.logPath = (directoryPath as NSString).appendingPathComponent("toggle-overlay-app.log")
        self.maxBytes = maxBytes
        self.verboseToStderr = verboseToStderr
    }

    public func log(bundleID: String, message: String) {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let timestamp = formatter.string(from: Date())
        let line = "\(timestamp) bundle=\(bundleID) \(message)\n"

        if verboseToStderr {
            FileHandle.standardError.write(Data(line.utf8))
        }

        rotateIfNeeded()

        let data = Data(line.utf8)
        if let handle = FileHandle(forWritingAtPath: logPath) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: URL(fileURLWithPath: logPath), options: .atomic)
        }
    }

    private func rotateIfNeeded() {
        guard let attrs = try? fileManager.attributesOfItem(atPath: logPath),
              let size = attrs[.size] as? UInt64,
              size >= maxBytes
        else {
            return
        }

        let backupPath = logPath + ".1"
        try? fileManager.removeItem(atPath: backupPath)
        try? fileManager.moveItem(atPath: logPath, toPath: backupPath)
    }
}
