import Foundation

public protocol EnvironmentReading {
    func value(for key: String) -> String?
}

public struct ProcessEnvironment: EnvironmentReading {
    public init() {}
    public func value(for key: String) -> String? {
        ProcessInfo.processInfo.environment[key]
    }
}

public protocol FileSystemReading {
    func fileExists(at path: String) -> Bool
    func removeItem(at path: String) throws
}

public struct DefaultFileSystem: FileSystemReading {
    public init() {}
    public func fileExists(at path: String) -> Bool {
        FileManager.default.fileExists(atPath: path)
    }
    public func removeItem(at path: String) throws {
        try FileManager.default.removeItem(atPath: path)
    }
}

public final class PanicChecker {
    public static let envVar = "SCREENLOCK_PANIC"

    public static var defaultSentinelPath: String {
        (NSHomeDirectory() as NSString).appendingPathComponent(".screenlock-panic")
    }

    private let env: EnvironmentReading
    private let fs: FileSystemReading
    private let sentinelPath: String

    public init(env: EnvironmentReading = ProcessEnvironment(),
                fs: FileSystemReading = DefaultFileSystem(),
                sentinelPath: String = PanicChecker.defaultSentinelPath) {
        self.env = env
        self.fs = fs
        self.sentinelPath = sentinelPath
    }

    public func shouldPanic() -> Bool {
        if env.value(for: Self.envVar) == "1" { return true }
        if fs.fileExists(at: sentinelPath) { return true }
        return false
    }

    public func consumeSentinel() {
        if fs.fileExists(at: sentinelPath) {
            try? fs.removeItem(at: sentinelPath)
        }
    }
}

public final class FakeEnvironment: EnvironmentReading {
    public var values: [String: String] = [:]
    public init(_ initial: [String: String] = [:]) { values = initial }
    public func value(for key: String) -> String? { values[key] }
}

public final class FakeFileSystem: FileSystemReading {
    public var files: Set<String> = []
    public var removed: [String] = []
    public init(_ initial: [String] = []) { files = Set(initial) }
    public func fileExists(at path: String) -> Bool { files.contains(path) }
    public func removeItem(at path: String) throws {
        if !files.contains(path) {
            throw NSError(domain: NSCocoaErrorDomain, code: NSFileNoSuchFileError, userInfo: nil)
        }
        files.remove(path)
        removed.append(path)
    }
}
