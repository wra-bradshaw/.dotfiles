import Foundation
import OverlayAppCore
import Testing

@Suite("StateStore")
struct StateStoreTests {
    private func withTempDir(_ body: (String) throws -> Void) throws {
        let dir = (NSTemporaryDirectory() as NSString).appendingPathComponent(
            "overlay-state-tests-\(UUID().uuidString)"
        )
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(atPath: dir) }
        try body(dir)
    }

    @Test("Save, load, list, and remove JSON state")
    func saveLoadAndRemoveJSONState() throws {
        try withTempDir { tempDir in
            let store = FileStateStore(directoryPath: tempDir)
            let saved = StashedOverlayState(
                bundleID: "com.apple.Music",
                pid: 1234,
                savedAt: Date(timeIntervalSince1970: 1_700_000_000),
                windows: [
                    SavedWindowFrame(
                        windowID: 31493,
                        title: "Music",
                        index: 0,
                        frame: Rect(x: 419, y: 115, width: 1238, height: 600),
                        stashedOrigin: Point(x: 1678, y: 115)
                    ),
                ]
            )

            try store.save(saved, bundleID: "com.apple.Music")
            let loaded = store.load(bundleID: "com.apple.Music")

            #expect(loaded?.bundleID == "com.apple.Music")
            #expect(loaded?.pid == 1234)
            #expect(loaded?.windows.count == 1)
            #expect(loaded?.windows.first?.windowID == 31493)
            #expect(loaded?.windows.first?.frame == Rect(x: 419, y: 115, width: 1238, height: 600))
            #expect(store.listSavedBundles() == ["com.apple.Music"])

            store.remove(bundleID: "com.apple.Music")
            #expect(store.load(bundleID: "com.apple.Music") == nil)
        }
    }

    @Test("Migrates legacy .frames file and cleans it up")
    func migratesLegacyFramesFile() throws {
        try withTempDir { tempDir in
            let store = FileStateStore(directoryPath: tempDir)
            let legacyPath = store.legacyFramesPath(for: "com.apple.Music")
            try "0 419 115 1238 600\n".write(toFile: legacyPath, atomically: true, encoding: .utf8)

            let loaded = store.load(bundleID: "com.apple.Music")
            #expect(loaded?.version == 1)
            #expect(loaded?.windows.count == 1)
            #expect(loaded?.windows.first?.frame == Rect(x: 419, y: 115, width: 1238, height: 600))

            store.remove(bundleID: "com.apple.Music")
            #expect(!FileManager.default.fileExists(atPath: legacyPath))
        }
    }

    @Test("Corrupt JSON returns nil safely")
    func corruptJSONReturnsNil() throws {
        try withTempDir { tempDir in
            let store = FileStateStore(directoryPath: tempDir)
            let jsonPath = store.stateFilePath(for: "com.example.Bad")
            try "{not valid json".write(toFile: jsonPath, atomically: true, encoding: .utf8)

            #expect(store.load(bundleID: "com.example.Bad") == nil)
        }
    }
}
