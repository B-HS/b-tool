import Foundation
import XCTest

final class LocalizationCatalogTests: XCTestCase {
    private static let catalogPath = "Sources/Resources/Localizable.xcstrings"
    private static let translatedLanguages = ["en", "ja"]
    private static let translatedState = "translated"

    func testEveryStringIsTranslatedWithMatchingFormatSpecifiers() throws {
        let strings = try XCTUnwrap(try loadCatalog()["strings"] as? [String: [String: Any]])
        XCTAssertFalse(strings.isEmpty)

        for (key, entry) in strings where entry["shouldTranslate"] as? Bool != false {
            let localizations = entry["localizations"] as? [String: [String: Any]]
            for language in Self.translatedLanguages {
                let unit = localizations?[language]?["stringUnit"] as? [String: String]
                XCTAssertEqual(unit?["state"], Self.translatedState, "\(language) missing for \(key)")
                let value = unit?["value"] ?? ""
                XCTAssertFalse(value.isEmpty, "\(language) empty for \(key)")
                XCTAssertEqual(specifiers(in: value), specifiers(in: key), "\(language) specifiers differ for \(key)")
            }
        }
    }

    private func loadCatalog() throws -> [String: Any] {
        let repositoryRoot = URL(filePath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let data = try Data(contentsOf: repositoryRoot.appending(path: Self.catalogPath))
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func specifiers(in text: String) -> [String] {
        text.matches(of: /%(?:\d+\$)?(lld|ld|d|lf|f|@)/).map { String($0.output.1) }.sorted()
    }
}
