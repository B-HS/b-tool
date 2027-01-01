import AppKit
import CoreGraphics
import DisplayKit
import Observation

@MainActor
@Observable
final class DisplayTool {
    private static let confirmationSeconds = 10
    private static let observationTimeout = Duration.seconds(10)
    private static let observationInterval = Duration.milliseconds(100)

    struct Confirmation: Equatable {
        let displayName: String
        let angle: RotationAngle
        var remainingSeconds: Int
    }

    private(set) var displays: [DisplayInfo] = []
    private(set) var busyDisplay: CGDirectDisplayID?
    private(set) var confirmation: Confirmation?
    private(set) var errorMessage: String?
    private(set) var isRunning = false

    private let manager: any DisplayRotating
    @ObservationIgnored private var screenTask: Task<Void, Never>?
    @ObservationIgnored private var answer: CheckedContinuation<Bool, Never>?
    @ObservationIgnored private var countdown: Task<Void, Never>?
    @ObservationIgnored var onConfirmationChange: (() -> Void)?

    init(manager: any DisplayRotating = DisplayManager()) {
        self.manager = manager
    }

    func start() {
        guard !isRunning else {
            return
        }
        isRunning = true
        refresh()
        screenTask = Task { [weak self] in
            let changes = NotificationCenter.default.notifications(named: NSApplication.didChangeScreenParametersNotification)
            for await _ in changes.map({ _ in () }) {
                self?.refresh()
            }
        }
    }

    func stop() {
        isRunning = false
        screenTask?.cancel()
        screenTask = nil
        resolve(keeping: false)
    }

    func refresh() {
        do {
            displays = try manager.onlineDisplays()
        } catch {
            displays = []
            errorMessage = error.localizedDescription
        }
    }

    func rotate(_ display: DisplayInfo, to angle: RotationAngle) {
        guard busyDisplay == nil, manager.currentRotation(of: display.id) != angle else {
            return
        }
        busyDisplay = display.id
        errorMessage = nil
        Task {
            await performRotation(of: display, to: angle)
            busyDisplay = nil
            refresh()
        }
    }

    func resolve(keeping isKept: Bool) {
        countdown?.cancel()
        countdown = nil
        if confirmation != nil {
            confirmation = nil
            onConfirmationChange?()
        }
        answer?.resume(returning: isKept)
        answer = nil
    }

    func clearError() {
        errorMessage = nil
    }

    func openDisplaySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Displays-Settings.extension") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private func performRotation(of display: DisplayInfo, to angle: RotationAngle) async {
        let previous = manager.currentRotation(of: display.id)
        do {
            try manager.setRotation(angle, for: display.id)
            guard await waitForRotation(angle, of: display.id) else {
                try? manager.setRotation(previous, for: display.id)
                throw DisplayRotationError.changeNotObserved
            }
            refresh()
            guard await !confirm(display, angle: angle) else {
                return
            }
            try manager.setRotation(previous, for: display.id)
            guard await waitForRotation(previous, of: display.id) else {
                throw DisplayRotationError.changeNotObserved
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func waitForRotation(_ angle: RotationAngle, of display: CGDirectDisplayID) async -> Bool {
        let deadline = ContinuousClock.now + Self.observationTimeout
        while manager.currentRotation(of: display) != angle {
            guard ContinuousClock.now < deadline else {
                return false
            }
            try? await Task.sleep(for: Self.observationInterval)
        }
        return true
    }

    private func confirm(_ display: DisplayInfo, angle: RotationAngle) async -> Bool {
        confirmation = Confirmation(displayName: display.name, angle: angle, remainingSeconds: Self.confirmationSeconds)
        onConfirmationChange?()
        countdown = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled, let remaining = self.confirmation?.remainingSeconds else {
                    return
                }
                guard remaining > 1 else {
                    self.resolve(keeping: false)
                    return
                }
                self.confirmation?.remainingSeconds = remaining - 1
            }
        }
        return await withCheckedContinuation { answer = $0 }
    }
}
