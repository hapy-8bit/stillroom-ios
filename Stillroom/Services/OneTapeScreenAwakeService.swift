import SwiftUI
import UIKit

/// Manages foreground screen-awake behavior with a 5-minute touch-inactivity
/// timeout so desk listening stays visible while interacting, then lets iOS
/// sleep the display naturally while audio continues playing.
@MainActor
final class OneTapeScreenAwakeService {
    static let defaultInactivityTimeout: TimeInterval = 5 * 60

    private let inactivityTimeout: TimeInterval
    private var previousValue: Bool?
    private var isEnabled = false
    private var isActive = false
    private var sleepTask: Task<Void, Never>?
    private var lastTouchUptime: TimeInterval = -.infinity

    init(inactivityTimeout: TimeInterval = OneTapeScreenAwakeService.defaultInactivityTimeout) {
        self.inactivityTimeout = max(1, inactivityTimeout)
    }

    deinit {
        sleepTask?.cancel()
    }

    func update(enabled: Bool, active: Bool) {
        isEnabled = enabled
        isActive = active
        guard active else {
            restore()
            return
        }
        if previousValue == nil {
            previousValue = UIApplication.shared.isIdleTimerDisabled
        }
        if enabled {
            engageAndScheduleTimeout()
        } else {
            sleepTask?.cancel()
            sleepTask = nil
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    /// Resets the 5-minute inactivity sleep countdown whenever the user touches
    /// the screen. Debounced to 1s so continuous drags never churn async tasks.
    func noteUserInteraction() {
        guard isActive, isEnabled else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastTouchUptime >= 1.0 || !UIApplication.shared.isIdleTimerDisabled else { return }
        lastTouchUptime = now
        engageAndScheduleTimeout()
    }

    private func engageAndScheduleTimeout() {
        UIApplication.shared.isIdleTimerDisabled = true
        sleepTask?.cancel()
        let timeout = inactivityTimeout
        sleepTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(timeout))
                try Task.checkCancellation()
            } catch { return }
            guard let self, self.isActive, self.isEnabled else { return }
            // Allow system display sleep after 5 minutes of no touch; audio stays active.
            UIApplication.shared.isIdleTimerDisabled = false
            self.sleepTask = nil
        }
    }

    private func restore() {
        sleepTask?.cancel()
        sleepTask = nil
        guard let previousValue else { return }
        // Restore the policy owned by the preceding screen when this scene
        // leaves the foreground; no process-wide preference survives this host.
        UIApplication.shared.isIdleTimerDisabled = previousValue
        self.previousValue = nil
    }
}

/// Passive window-level touch detector that resets the 5-minute sleep countdown
/// without consuming, delaying, or interfering with any SwiftUI gesture or control.
struct OneTapeTouchActivityObserver: UIViewRepresentable {
    let onTouch: () -> Void

    func makeUIView(context: Context) -> TouchObserverHostView {
        let view = TouchObserverHostView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.onTouch = onTouch
        return view
    }

    func updateUIView(_ uiView: TouchObserverHostView, context: Context) {
        uiView.onTouch = onTouch
    }

    static func dismantleUIView(_ uiView: TouchObserverHostView, coordinator: ()) {
        uiView.detach()
    }
}

final class TouchObserverHostView: UIView {
    var onTouch: (() -> Void)?
    private weak var attachedWindow: UIWindow?
    private var recognizer: PassiveTouchActivityRecognizer?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        detach()
        guard let window else { return }
        let spy = PassiveTouchActivityRecognizer { [weak self] in
            self?.onTouch?()
        }
        window.addGestureRecognizer(spy)
        attachedWindow = window
        recognizer = spy
    }

    func detach() {
        if let recognizer, let attachedWindow {
            attachedWindow.removeGestureRecognizer(recognizer)
        }
        recognizer = nil
        attachedWindow = nil
    }

    deinit {
        detach()
    }
}

private final class PassiveTouchActivityRecognizer: UIGestureRecognizer {
    private let onTouch: () -> Void

    init(onTouch: @escaping () -> Void) {
        self.onTouch = onTouch
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        onTouch()
        // Immediately fail so this recognizer never participates in gesture arbitration.
        state = .failed
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
}
