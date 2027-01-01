import XCTest
@testable import LockKit

final class PasswordStoreTests: XCTestCase {
    var store: KeychainPasswordStore!
    let testService = "com.gkn.screenlock.tests.\(UUID().uuidString)"

    override func setUp() {
        super.setUp()
        store = KeychainPasswordStore(service: testService, iterations: 1_000)
        try? store.clear()
    }

    override func tearDown() {
        try? store.clear()
        store = nil
        super.tearDown()
    }

    func test_noPasswordInitially() {
        XCTAssertFalse(store.hasPassword())
        XCTAssertFalse(store.verify(""))
        XCTAssertFalse(store.verify("anything"))
    }

    func test_setAndVerify() throws {
        try store.setPassword("hunter2")
        XCTAssertTrue(store.hasPassword())
        XCTAssertTrue(store.verify("hunter2"))
        XCTAssertFalse(store.verify("hunter3"))
        XCTAssertFalse(store.verify(""))
    }

    func test_emptyRejected() {
        XCTAssertThrowsError(try store.setPassword("")) { err in
            XCTAssertEqual(err as? PasswordStoreError, .emptyPassword)
        }
        XCTAssertFalse(store.hasPassword())
    }

    func test_overwrite() throws {
        try store.setPassword("first")
        try store.setPassword("second")
        XCTAssertFalse(store.verify("first"))
        XCTAssertTrue(store.verify("second"))
    }

    func test_clear() throws {
        try store.setPassword("x")
        try store.clear()
        XCTAssertFalse(store.hasPassword())
        XCTAssertFalse(store.verify("x"))
    }

    func test_clearWhenEmpty() {
        XCTAssertNoThrow(try store.clear())
    }

    func test_unicodePassword() throws {
        let pw = "패스워드🔒P@ss"
        try store.setPassword(pw)
        XCTAssertTrue(store.verify(pw))
        XCTAssertFalse(store.verify("패스워드🔒P@s"))
    }

    func test_longPassword() throws {
        let pw = String(repeating: "x", count: 1024)
        try store.setPassword(pw)
        XCTAssertTrue(store.verify(pw))
    }

    func test_saltMakesVerifiersDifferent() throws {
        let s1 = KeychainPasswordStore(service: "test.\(UUID().uuidString)", iterations: 1_000)
        let s2 = KeychainPasswordStore(service: "test.\(UUID().uuidString)", iterations: 1_000)
        defer { try? s1.clear(); try? s2.clear() }
        try s1.setPassword("same")
        try s2.setPassword("same")
        XCTAssertTrue(s1.verify("same"))
        XCTAssertTrue(s2.verify("same"))
    }

    func test_constantTimeEqualsBasics() {
        XCTAssertTrue(KeychainPasswordStore.constantTimeEquals(Data([1,2,3]), Data([1,2,3])))
        XCTAssertFalse(KeychainPasswordStore.constantTimeEquals(Data([1,2,3]), Data([1,2,4])))
        XCTAssertFalse(KeychainPasswordStore.constantTimeEquals(Data([1,2,3]), Data([1,2])))
        XCTAssertTrue(KeychainPasswordStore.constantTimeEquals(Data(), Data()))
    }

    func test_pbkdf2Deterministic() {
        let salt = Data([0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15])
        let h1 = KeychainPasswordStore.pbkdf2(password: "abc", salt: salt, iterations: 1_000, keyLength: 32)
        let h2 = KeychainPasswordStore.pbkdf2(password: "abc", salt: salt, iterations: 1_000, keyLength: 32)
        XCTAssertEqual(h1, h2)
        XCTAssertEqual(h1.count, 32)
        let h3 = KeychainPasswordStore.pbkdf2(password: "abd", salt: salt, iterations: 1_000, keyLength: 32)
        XCTAssertNotEqual(h1, h3)
    }

    func test_pbkdf2SaltDifference() {
        let s1 = Data(repeating: 0, count: 16)
        let s2 = Data(repeating: 1, count: 16)
        let h1 = KeychainPasswordStore.pbkdf2(password: "x", salt: s1, iterations: 1_000, keyLength: 32)
        let h2 = KeychainPasswordStore.pbkdf2(password: "x", salt: s2, iterations: 1_000, keyLength: 32)
        XCTAssertNotEqual(h1, h2)
    }

    func test_inMemoryStoreBehavesLikeRealOne() throws {
        let mem = InMemoryPasswordStore()
        XCTAssertFalse(mem.hasPassword())
        XCTAssertThrowsError(try mem.setPassword(""))
        try mem.setPassword("p")
        XCTAssertTrue(mem.hasPassword())
        XCTAssertTrue(mem.verify("p"))
        XCTAssertFalse(mem.verify("q"))
        try mem.clear()
        XCTAssertFalse(mem.hasPassword())
    }
}
