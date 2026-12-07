import Darwin
import Foundation

public func safeBundleFileName(_ bundleID: String) -> String {
    String(bundleID.map { ch in
        (ch.isASCII && (ch.isLetter || ch.isNumber)) ? ch : "_"
    })
}

public func defaultTempDirectory() -> String {
    if let env = ProcessInfo.processInfo.environment["TMPDIR"], !env.isEmpty {
        return env
    }
    return "/tmp"
}

public final class FileLockManager: LockManager, @unchecked Sendable {
    private let directory: String

    public init(directory: String = defaultTempDirectory()) {
        self.directory = directory
    }

    public func withLock<T>(
        bundleID: String,
        timeoutSeconds: Double = 0.25,
        _ body: () throws -> T
    ) throws -> T {
        let path = (directory as NSString).appendingPathComponent(
            "toggle-overlay-app.\(safeBundleFileName(bundleID)).lock"
        )

        let fd = open(path, O_CREAT | O_RDWR, 0o600)
        guard fd >= 0 else {
            return try body()
        }
        defer {
            flock(fd, LOCK_UN)
            close(fd)
        }

        let deadline = Date().addingTimeInterval(timeoutSeconds)
        while true {
            if flock(fd, LOCK_EX | LOCK_NB) == 0 {
                break
            }
            if errno != EWOULDBLOCK && errno != EAGAIN {
                break
            }
            if Date() >= deadline {
                throw OverlayError.lockBusy(bundleID: bundleID)
            }
            usleep(10_000) // 10ms
        }

        return try body()
    }
}
