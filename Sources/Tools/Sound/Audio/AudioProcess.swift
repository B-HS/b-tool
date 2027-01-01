import CoreAudio
import Darwin
import Foundation

struct AudioProcess: Identifiable, Hashable {
    private static let appExtension = "app"
    private static let pathCapacity = 4096

    let id: AudioObjectID
    let pid: pid_t
    let bundleID: String?
    let name: String
    let appURL: URL?

    static func outermostAppURL(of pid: pid_t) -> URL? {
        var buffer = [UInt8](repeating: 0, count: pathCapacity)
        let length = Int(proc_pidpath(pid, &buffer, UInt32(buffer.count)))
        guard length > 0 else {
            return nil
        }
        return outermostAppURL(containing: URL(filePath: String(decoding: buffer.prefix(length), as: UTF8.self)))
    }

    static func outermostAppURL(containing executable: URL) -> URL? {
        let components = executable.pathComponents
        guard let index = components.firstIndex(where: { $0.hasSuffix(".\(appExtension)") }) else {
            return nil
        }
        return URL(filePath: NSString.path(withComponents: Array(components[...index])))
    }
}
