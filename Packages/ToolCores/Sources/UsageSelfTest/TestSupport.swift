import Foundation
import UsageCore

struct ExpectationFailure: Error, CustomStringConvertible {
  let description: String
}

final class TestReporter: @unchecked Sendable {
  private let lock = NSLock()
  private var passed = 0
  private var failures: [String] = []
  private var currentSuite = ""

  func beginSuite(_ name: String) {
    lock.lock()
    currentSuite = name
    lock.unlock()
    print("\n== \(name) ==")
  }

  func record(name: String, error: Error?) {
    lock.lock()
    if let error {
      let line = "FAIL [\(currentSuite)] \(name): \(error)"
      failures.append(line)
      print(line)
    } else {
      passed += 1
      print("ok   \(name)")
    }
    lock.unlock()
  }

  func finish() -> Int32 {
    lock.lock()
    defer { lock.unlock() }
    print("\n결과: 통과 \(passed), 실패 \(failures.count)")
    if !failures.isEmpty {
      print("실패 목록:")
      for failure in failures {
        print("- \(failure)")
      }
      return 1
    }
    return 0
  }
}

let reporter = TestReporter()

func suite(_ name: String) {
  reporter.beginSuite(name)
}

func test(_ name: String, _ body: () async throws -> Void) async {
  do {
    try await body()
    reporter.record(name: name, error: nil)
  } catch {
    reporter.record(name: name, error: error)
  }
}

@MainActor
func testOnMain(_ name: String, _ body: @MainActor () async throws -> Void) async {
  do {
    try await body()
    reporter.record(name: name, error: nil)
  } catch {
    reporter.record(name: name, error: error)
  }
}

func expect(_ condition: @autoclosure () -> Bool, _ message: String = "", line: Int = #line) throws {
  if !condition() {
    throw ExpectationFailure(description: "\(message) (line \(line))")
  }
}

func expectEqual<T: Equatable>(_ actual: T, _ expected: T, _ label: String = "", line: Int = #line) throws {
  if actual != expected {
    throw ExpectationFailure(description: "\(label) expected \(expected), got \(actual) (line \(line))")
  }
}

func expectClose(_ actual: Double, _ expected: Double, tolerance: Double = 0.0001, _ label: String = "", line: Int = #line) throws {
  if abs(actual - expected) > tolerance {
    throw ExpectationFailure(description: "\(label) expected \(expected), got \(actual) (line \(line))")
  }
}

final class LockedBox<Value>: @unchecked Sendable {
  private let lock = NSLock()
  private var value: Value

  init(_ value: Value) {
    self.value = value
  }

  func get() -> Value {
    lock.lock()
    defer { lock.unlock() }
    return value
  }

  func set(_ newValue: Value) {
    lock.lock()
    value = newValue
    lock.unlock()
  }

  func update(_ body: (inout Value) -> Void) {
    lock.lock()
    body(&value)
    lock.unlock()
  }
}

final class StubHTTPClient: HTTPClient, @unchecked Sendable {
  typealias Handler = @Sendable (HTTPRequest) async throws -> HTTPResponse

  private let lock = NSLock()
  private var handler: Handler
  private var captured: [HTTPRequest] = []

  init(handler: @escaping Handler) {
    self.handler = handler
  }

  func setHandler(_ handler: @escaping Handler) {
    lock.lock()
    self.handler = handler
    lock.unlock()
  }

  var requests: [HTTPRequest] {
    lock.lock()
    defer { lock.unlock() }
    return captured
  }

  func send(_ request: HTTPRequest) async throws -> HTTPResponse {
    let handler = lock.withLock {
      captured.append(request)
      return self.handler
    }
    return try await handler(request)
  }
}

func jsonData(_ object: Any) -> Data {
  (try? JSONSerialization.data(withJSONObject: object)) ?? Data()
}

func response(_ status: Int, _ object: Any? = nil, headers: [String: String] = [:]) -> HTTPResponse {
  HTTPResponse(statusCode: status, headers: headers, body: object.map(jsonData) ?? Data())
}

func temporaryDirectory(_ name: String) -> URL {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent("usager-selftest-\(name)-\(UUID().uuidString)", isDirectory: true)
  try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
  return url
}

func writeFile(_ url: URL, _ data: Data) {
  try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
  try? data.write(to: url)
}
