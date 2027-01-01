import Foundation

public protocol Logging {
    func log(_ message: String, file: String, line: Int)
}

public extension Logging {
    func log(_ message: String, file: String = #file, line: Int = #line) {
        log(message, file: file, line: line)
    }
}

public final class FileLogger: Logging {
    private let url: URL
    private let queue = DispatchQueue(label: "com.bhs.btool.lock.logger")

    public init() {
        let logsDir = FileManager.default
            .urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Logs", isDirectory: true)
            .appendingPathComponent("b-tool", isDirectory: true)
        try? FileManager.default.createDirectory(at: logsDir, withIntermediateDirectories: true)
        self.url = logsDir.appendingPathComponent("lock.log")
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: nil)
        }
    }

    public func log(_ message: String, file: String, line: Int) {
        let ts = ISO8601DateFormatter().string(from: Date())
        let entry = "\(ts) [\((file as NSString).lastPathComponent):\(line)] \(message)\n"
        queue.async { [url] in
            guard let data = entry.data(using: .utf8) else { return }
            if let handle = try? FileHandle(forWritingTo: url) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            }
        }
    }
}

public final class InMemoryLogger: Logging {
    private let queue = DispatchQueue(label: "com.bhs.btool.lock.memlogger")
    private var _entries: [String] = []

    public init() {}

    public var entries: [String] {
        queue.sync { _entries }
    }

    public func log(_ message: String, file: String, line: Int) {
        queue.sync { _entries.append(message) }
    }
}
