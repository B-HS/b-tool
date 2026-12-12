import AppKit
import Darwin
import GestureCore
import OSLog

@MainActor
final class SystemCommandPerformer: SystemCommandPerforming {
    private typealias DockNotificationFunction = @convention(c) (CFString, Int32) -> Void

    private static let applicationServicesPath = "/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices"
    private static let dockNotificationSymbol = "CoreDockSendNotification"
    private static let scriptRunnerPath = "/usr/bin/osascript"
    private static let browserProbeURL = URL(string: "http:")
    private static let fallbackBrowser = ApplicationIdentity(bundleIdentifier: "com.apple.Safari", displayName: "Safari")

    private lazy var sendDockNotification = Self.loadDockNotificationFunction()

    func send(_ command: SystemCommand) throws(ActionFailure) {
        if let sendDockNotification {
            sendDockNotification(command.dockNotificationName as CFString, 0)
            return
        }
        guard let fallback = command.fallbackLaunch, FileManager.default.fileExists(atPath: fallback.applicationPath) else {
            throw .systemCommandUnavailable
        }
        openApplication(at: URL(fileURLWithPath: fallback.applicationPath), arguments: fallback.arguments)
    }

    func launchApplication(_ application: ApplicationIdentity) throws(ActionFailure) {
        guard let applicationURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: application.bundleIdentifier) else {
            throw .applicationNotFound(application.displayName)
        }
        openApplication(at: applicationURL, arguments: [])
    }

    func launchDefaultBrowser() throws(ActionFailure) {
        let browserURL = Self.browserProbeURL.flatMap(NSWorkspace.shared.urlForApplication(toOpen:))
            ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.fallbackBrowser.bundleIdentifier)
        guard let browserURL else {
            throw .applicationNotFound(Self.fallbackBrowser.displayName)
        }
        openApplication(at: browserURL, arguments: [])
    }

    func openFile(atPath path: String) throws(ActionFailure) {
        let name = FileManager.default.displayName(atPath: path)
        guard FileManager.default.fileExists(atPath: path) else {
            throw .fileNotFound(name)
        }
        guard NSWorkspace.shared.open(URL(fileURLWithPath: path)) else {
            throw .fileNotOpened(name)
        }
    }

    func runScript(atPath path: String) async throws(ActionFailure) {
        let name = FileManager.default.displayName(atPath: path)
        guard FileManager.default.fileExists(atPath: path) else {
            throw .fileNotFound(name)
        }
        let result = await Self.runProcess(atPath: Self.scriptRunnerPath, arguments: [path])
        guard result.status == 0 else {
            Logger.coreActions.coreLog(.notice, "script exited with status \(result.status)")
            let detail = result.errorOutput.trimmingCharacters(in: .whitespacesAndNewlines)
            throw .scriptFailed(name, detail: detail.isEmpty ? String(result.status) : detail)
        }
    }

    func openURL(_ address: String) throws(ActionFailure) {
        guard let url = URL(string: address), url.scheme != nil, NSWorkspace.shared.open(url) else {
            throw .websiteNotOpened(address)
        }
    }

    private func openApplication(at applicationURL: URL, arguments: [String]) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.arguments = arguments
        NSWorkspace.shared.openApplication(at: applicationURL, configuration: configuration) { _, error in
            guard error != nil else {
                return
            }
            Logger.coreActions.coreLog(.error, "application launch failed")
        }
    }

    private static func loadDockNotificationFunction() -> DockNotificationFunction? {
        guard let handle = dlopen(applicationServicesPath, RTLD_LAZY), let symbol = dlsym(handle, dockNotificationSymbol) else {
            Logger.coreActions.coreLog(.notice, "CoreDockSendNotification is unavailable, using fallbacks")
            return nil
        }
        return unsafeBitCast(symbol, to: DockNotificationFunction.self)
    }

    private nonisolated static func runProcess(
        atPath executablePath: String,
        arguments: [String]
    ) async -> (status: Int32, errorOutput: String) {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                let errorPipe = Pipe()
                process.executableURL = URL(fileURLWithPath: executablePath)
                process.arguments = arguments
                process.standardOutput = FileHandle.nullDevice
                process.standardError = errorPipe
                do {
                    try process.run()
                } catch {
                    continuation.resume(returning: (-1, error.localizedDescription))
                    return
                }
                let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                continuation.resume(returning: (process.terminationStatus, String(decoding: errorData, as: UTF8.self)))
            }
        }
    }
}
