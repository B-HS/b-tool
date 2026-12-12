import Foundation
import GestureCore
import OSLog

@MainActor
final class JSONSettingsStore: SettingsPersisting {
    private static let saveDelay = Duration.milliseconds(250)
    private static let directoryName = "FourGesture"
    private static let fileName = "settings.json"
    private static let unreadableMarker = ".unreadable-"
    private static let backupDateFormat = "yyyyMMdd-HHmmss-SSS"
    private static let backupDateLocale = Locale(identifier: "en_US_POSIX")

    static var defaultFileURL: URL {
        URL.applicationSupportDirectory.appending(path: directoryName).appending(path: fileName)
    }

    private let fileURL: URL
    private var pendingSettings: GestureSettings?
    private var saveTask: Task<Void, Never>?
    private var isWritingBlocked = false

    convenience init() {
        self.init(fileURL: Self.defaultFileURL)
    }

    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    func load() -> GestureSettings {
        flush()
        let settings = readSettings()
        CoreLogFilter.shared.apply(settings.preferences.logLevel)
        return settings
    }

    func save(_ settings: GestureSettings) {
        CoreLogFilter.shared.apply(settings.preferences.logLevel)
        pendingSettings = settings
        saveTask?.cancel()
        saveTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.saveDelay)
            guard let self, !Task.isCancelled else {
                return
            }
            self.flush()
        }
    }

    func flush() {
        saveTask?.cancel()
        saveTask = nil
        guard let settings = pendingSettings else {
            return
        }
        pendingSettings = nil
        write(settings)
    }

    private func readSettings() -> GestureSettings {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch CocoaError.fileReadNoSuchFile {
            return .defaults
        } catch {
            Logger.coreSettings.coreLog(.error, "settings file could not be read: \(error.localizedDescription)")
            backUpUnreadableFile()
            return .defaults
        }
        do {
            return try JSONDecoder().decode(GestureSettings.self, from: data)
        } catch {
            Logger.coreSettings.coreLog(.error, "settings file could not be decoded: \(error.localizedDescription)")
            backUpUnreadableFile()
            return .defaults
        }
    }

    private func backUpUnreadableFile() {
        let formatter = DateFormatter()
        formatter.locale = Self.backupDateLocale
        formatter.dateFormat = Self.backupDateFormat
        let backupURL = fileURL.deletingLastPathComponent()
            .appending(path: fileURL.lastPathComponent + Self.unreadableMarker + formatter.string(from: .now))
        do {
            try FileManager.default.moveItem(at: fileURL, to: backupURL)
            Logger.coreSettings.coreLog(.notice, "unreadable settings moved to \(backupURL.lastPathComponent)")
        } catch {
            isWritingBlocked = true
            Logger.coreSettings.coreLog(.error, "unreadable settings could not be backed up: \(error.localizedDescription)")
        }
    }

    private func write(_ settings: GestureSettings) {
        guard !isWritingBlocked else {
            Logger.coreSettings.coreLog(.error, "settings not saved because the unreadable file was not backed up")
            return
        }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(settings).write(to: fileURL, options: .atomic)
        } catch {
            Logger.coreSettings.coreLog(.error, "settings could not be saved: \(error.localizedDescription)")
        }
    }
}
