import XCTest
@testable import BTool

final class LegacyImportTests: XCTestCase {
    private let domain = "com.bhs.btool.tests.\(UUID().uuidString)"
    private lazy var directory = URL.temporaryDirectory.appending(path: domain)
    private lazy var defaults = UserDefaults(suiteName: domain) ?? .standard

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
        defaults.removePersistentDomain(forName: domain)
    }

    func testFilesAndDefaultsAreCopiedWithoutTouchingTheOriginals() throws {
        try write("old sound", to: "VSLight/settings.json")
        try write("old gestures", to: "FourGesture/settings.json")
        try write("newer gestures", to: "b-tool/gestures.json")
        try write("[]", to: LegacyImport.usageAccountsPath)
        defaults.set(0.5, forKey: "cs.opacity")
        let legacy: [String: Any] = ["cs.radius": 120.0, "cs.opacity": 0.9]
        let legacyImport = LegacyImport(applicationSupport: directory, defaults: defaults) { source, key in
            source == "com.hyunseokbyun.cursorspotlight" ? legacy[key] : nil
        }

        legacyImport.run()

        XCTAssertEqual(try read("b-tool/sound.json"), "old sound")
        XCTAssertEqual(try read("b-tool/gestures.json"), "newer gestures")
        XCTAssertEqual(try read("VSLight/settings.json"), "old sound")
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appending(path: "b-tool/switcher.json").path))
        XCTAssertEqual(defaults.double(forKey: "cs.radius"), 120)
        XCTAssertEqual(defaults.double(forKey: "cs.opacity"), 0.5)
        XCTAssertTrue(legacyImport.hasUsageAccounts)
    }

    private func write(_ text: String, to path: String) throws {
        let url = directory.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    private func read(_ path: String) throws -> String {
        String(decoding: try Data(contentsOf: directory.appending(path: path)), as: UTF8.self)
    }
}
