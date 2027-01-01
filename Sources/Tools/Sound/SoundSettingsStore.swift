import Foundation
import Observation
import OSLog

@MainActor
@Observable
final class SoundSettingsStore {
    var settings: SoundSettings {
        didSet {
            scheduleSave()
        }
    }

    private let fileURL: URL
    private let logger = Logger(subsystem: "com.bhs.btool", category: "settings")
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    init(fileURL: URL = SoundSettingsStore.defaultFileURL) {
        self.fileURL = fileURL
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(SoundSettings.self, from: data) {
            settings = decoded
        } else {
            settings = SoundSettings()
        }
    }

    static var defaultFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support")
        return base.appending(path: "b-tool/sound.json")
    }

    func flush() {
        saveTask?.cancel()
        saveTask = nil
        saveNow()
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard let self, !Task.isCancelled else {
                return
            }
            self.saveNow()
        }
    }

    private func saveNow() {
        do {
            let directory = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(settings)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            logger.error("sound settings could not be saved: \(error.localizedDescription, privacy: .public)")
        }
    }
}
