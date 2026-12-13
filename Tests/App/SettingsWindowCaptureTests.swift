import AppKit
import GestureCore
import SwiftUI
import XCTest
@testable import FourGesture

@MainActor
final class SettingsWindowCaptureTests: XCTestCase {
    private static let directoryEnvironmentKey = "FOURGESTURE_UI_CAPTURE_DIRECTORY"
    private static let settleInterval: TimeInterval = 0.8
    private static let listSize = CGSize(width: 580, height: 600)
    private static let fullGeneralHeight: CGFloat = 1300
    private static let defaultProposedWidth: CGFloat = 1000
    private static let maximumCaptureHeight: CGFloat = 2000
    private static let sampleStrokePointCount = 40
    private static let sampleHint = "S"
    private static let longDetail = "execution error: Not authorized to send Apple events to Finder. (-1743)"
    private static let sampleDroppedEntryCount = 3
    private static let dialogTextWidth: CGFloat = 420
    private static let presetFailures: [BindingPresetFailure] = [
        .unreadable, .tooLarge, .notAPreset, .newerFormatVersion, .exportFailed(reason: "You don't have permission to save the file."),
    ]
    private static let safariScope = BindingScope.application(
        bundleIdentifier: PreviewAppServices.safariApplication.bundleIdentifier
    )

    func testCaptureSettingsWindowAndFeedbackViews() throws {
        guard let path = ProcessInfo.processInfo.environment[Self.directoryEnvironmentKey] else {
            throw XCTSkip("Set \(Self.directoryEnvironmentKey) to capture the settings window.")
        }
        let directory = URL(filePath: path, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let model = PreviewAppServices.sample.makeLaunchedModel()

        let controller = SettingsWindowController(model: model)
        let settingsWindow = controller.loadWindow()
        showInvisibly(settingsWindow)
        for (index, tab) in SettingsTab.allCases.enumerated() {
            controller.select(tab)
            try capture(settingsWindow, named: "\(index + 1)-settings-\(tab)", in: directory)
        }
        settingsWindow.orderOut(nil)

        try capture(
            GeneralSettingsView().environment(model)
                .frame(width: SettingsTab.contentSize.width, height: Self.fullGeneralHeight),
            named: "1-settings-general-full",
            in: directory
        )
        try capture(
            BindingList(table: .constant(model.settings.trackpadBindings), scope: Self.safariScope) { _ in }
                .frame(width: Self.listSize.width, height: Self.listSize.height),
            named: "6-gestures-safari-scope",
            in: directory
        )
        try capture(ShortcutRecorderSheet { _ in }, named: "7-shortcut-sheet", in: directory)
        try capture(WebsiteEntrySheet { _ in }, named: "8-website-sheet", in: directory)
        try capture(IndexRingCalibrationSheet().environment(model), named: "9-calibration-sheet", in: directory)
        try capture(
            CharacterDrawingOverlayView(path: Self.sampleStroke, showsStrokes: true, hint: Self.sampleHint),
            named: "10-drawing-overlay",
            in: directory
        )
        try capture(
            HStack {
                WindowManipulationIndicatorView(mode: .move)
                WindowManipulationIndicatorView(mode: .resize)
            }
            .padding(),
            named: "11-window-indicators",
            in: directory
        )
        try capture(
            VStack {
                ActionFailureNoticeView(message: ActionFailure.accessibilityPermissionMissing.message)
                ActionFailureNoticeView(message: ActionFailure.scriptFailed("Example.scpt", detail: Self.longDetail).message)
            },
            named: "12-failure-notices",
            in: directory,
            proposedWidth: ActionFailureNoticeView.maximumWidth
        )
        try capture(
            VStack(alignment: .leading) {
                MenuBarMenu {}
            }
            .environment(model)
            .padding(),
            named: "13-menu-content-strings",
            in: directory
        )
        let emptyModel = PreviewAppServices().makeLaunchedModel()
        try capture(
            Form {
                SystemGestureConflictSection()
            }
            .formStyle(.grouped)
            .environment(emptyModel)
            .frame(width: SettingsTab.contentSize.width),
            named: "14-conflicts-none",
            in: directory
        )
        try capture(
            GestureSettingsView().environment(emptyModel)
                .frame(width: SettingsTab.contentSize.width, height: SettingsTab.contentSize.height),
            named: "15-gestures-empty",
            in: directory
        )
        try capture(
            CharacterSettingsView().environment(emptyModel)
                .frame(width: SettingsTab.contentSize.width, height: SettingsTab.contentSize.height),
            named: "16-characters-empty",
            in: directory
        )
        try capture(
            presetDialogText(for: BindingPresetImport(
                preset: model.settings.bindingPreset,
                droppedEntryCount: Self.sampleDroppedEntryCount
            )),
            named: "17-preset-dialog-text",
            in: directory
        )
        try buildDescription.write(to: directory.appending(path: "build-info.txt"), atomically: true, encoding: .utf8)
    }

    private static var sampleStroke: [TouchPoint] {
        (0..<sampleStrokePointCount).map { index in
            let progress = Double(index) / Double(sampleStrokePointCount - 1)
            return TouchPoint(x: 0.5 + 0.22 * sin(progress * 2 * .pi), y: 0.85 - 0.7 * progress)
        }
    }

    private func presetDialogText(for presetImport: BindingPresetImport) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: presetImport.confirmationMessage)
            ForEach(Self.presetFailures, id: \.self) { failure in
                Divider()
                Text(verbatim: failure.errorDescription ?? "").bold()
                Text(verbatim: failure.failureReason ?? "")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: Self.dialogTextWidth, alignment: .leading)
        .padding()
    }

    private var buildDescription: String {
        let executable = Bundle.main.executableURL
        let modified = executable.flatMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]) }?
            .contentModificationDate
        return [
            "bundlePath=\(Bundle.main.bundlePath)",
            "executableModified=\(modified.map { $0.ISO8601Format() } ?? "-")",
            "capturedAt=\(Date.now.ISO8601Format())",
            "preferredLanguages=\(Locale.preferredLanguages.joined(separator: ","))",
            "preferredLocalizations=\(Bundle.main.preferredLocalizations.joined(separator: ","))",
        ].joined(separator: "\n")
    }

    private func capture(
        _ view: some View,
        named name: String,
        in directory: URL,
        proposedWidth: CGFloat = SettingsWindowCaptureTests.defaultProposedWidth
    ) throws {
        let hostingController = NSHostingController(rootView: view)
        hostingController.sizingOptions = []
        let size = hostingController.sizeThatFits(in: CGSize(width: proposedWidth, height: Self.maximumCaptureHeight))
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = hostingController.view
        window.setContentSize(size)
        showInvisibly(window)
        defer {
            window.orderOut(nil)
        }
        try capture(window, named: name, in: directory)
    }

    private func capture(_ window: NSWindow, named name: String, in directory: URL) throws {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: Self.settleInterval))
        let frameView = try XCTUnwrap(window.contentView?.superview)
        let bitmap = try XCTUnwrap(frameView.bitmapImageRepForCachingDisplay(in: frameView.bounds))
        frameView.cacheDisplay(in: frameView.bounds, to: bitmap)
        let data = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        try data.write(to: directory.appending(path: "\(name).png"))
    }

    private func showInvisibly(_ window: NSWindow) {
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.orderFrontRegardless()
    }
}
