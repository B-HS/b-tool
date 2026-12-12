import GestureCore
import XCTest
@testable import FourGesture

@MainActor
final class JSONSettingsStoreTests: XCTestCase {
    private static let unreadableMarker = ".unreadable-"
    private static let delayedSaveWait = Duration.milliseconds(600)

    func testMissingFileLoadsDefaultsWithoutBackup() throws {
        let directory = try makeTemporaryDirectory()
        let store = JSONSettingsStore(fileURL: settingsURL(in: directory))

        XCTAssertEqual(store.load(), .defaults)
        XCTAssertTrue(try backups(in: directory).isEmpty)
    }

    func testSavesAreMergedAndFlushedToDisk() throws {
        let directory = try makeTemporaryDirectory()
        let fileURL = settingsURL(in: directory)
        let store = JSONSettingsStore(fileURL: fileURL)
        var first = GestureSettings.defaults
        first.isEnabled = false
        var second = GestureSettings.defaults
        second.recognition.tapDuration = 0.3

        store.save(first)
        store.save(second)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
        store.flush()

        XCTAssertEqual(JSONSettingsStore(fileURL: fileURL).load(), second)
    }

    func testPendingSaveIsWrittenAfterDelay() async throws {
        let directory = try makeTemporaryDirectory()
        let fileURL = settingsURL(in: directory)
        let store = JSONSettingsStore(fileURL: fileURL)
        var settings = GestureSettings.defaults
        settings.preferences.showsMenuBarIcon = false

        store.save(settings)
        try await Task.sleep(for: Self.delayedSaveWait)

        XCTAssertEqual(JSONSettingsStore(fileURL: fileURL).load(), settings)
    }

    func testUnreadableFileIsBackedUpAndNeverOverwritten() throws {
        let directory = try makeTemporaryDirectory()
        let fileURL = settingsURL(in: directory)
        let original = Data("{ not json".utf8)
        try original.write(to: fileURL)
        let store = JSONSettingsStore(fileURL: fileURL)

        XCTAssertEqual(store.load(), .defaults)
        let backupsAfterLoad = try backups(in: directory)
        XCTAssertEqual(backupsAfterLoad.count, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))

        var settings = GestureSettings.defaults
        settings.isTrackpadEnabled = false
        store.save(settings)
        store.flush()

        XCTAssertEqual(try Data(contentsOf: try XCTUnwrap(backupsAfterLoad.first)), original)
        XCTAssertEqual(JSONSettingsStore(fileURL: fileURL).load(), settings)
    }

    func testTopLevelValueThatIsNotAnObjectIsBackedUp() throws {
        let directory = try makeTemporaryDirectory()
        let fileURL = settingsURL(in: directory)
        try Data("[]".utf8).write(to: fileURL)

        XCTAssertEqual(JSONSettingsStore(fileURL: fileURL).load(), .defaults)
        XCTAssertEqual(try backups(in: directory).count, 1)
    }

    func testLenientlyReadableFileIsKept() throws {
        let directory = try makeTemporaryDirectory()
        let fileURL = settingsURL(in: directory)
        try Data(#"{"isEnabled": false, "fieldFromNewerVersion": 1}"#.utf8).write(to: fileURL)

        let settings = JSONSettingsStore(fileURL: fileURL).load()

        XCTAssertFalse(settings.isEnabled)
        XCTAssertTrue(try backups(in: directory).isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))
    }

    private func makeTemporaryDirectory() throws -> URL {
        let directory = URL.temporaryDirectory.appending(path: "JSONSettingsStoreTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        return directory
    }

    private func settingsURL(in directory: URL) -> URL {
        directory.appending(path: "settings.json")
    }

    private func backups(in directory: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.contains(Self.unreadableMarker) }
    }
}
