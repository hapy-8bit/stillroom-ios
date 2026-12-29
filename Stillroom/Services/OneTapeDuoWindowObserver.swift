import SwiftUI
import UIKit

/// Coordinates active window display classification (`phone / front / open / pad`)
/// with `OneTapeApplicationDelegate` so interface orientation policies update
/// immediately when folding, unfolding, or rotating an iPhone Duo.
@MainActor
final class OneTapeDuoOrientationCoordinator: ObservableObject {
    static let shared = OneTapeDuoOrientationCoordinator()

    @Published private(set) var shape = OneTapeDuoWindowShape()
    private var policy = OneTapeDuoPolicy()
    private var lastRequestedMask: UIInterfaceOrientationMask?

    private init() {}

    var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        uiMask(from: policy.supportedOrientations)
    }

    func update(
        window: UIWindow?,
        size: CGSize,
        safeAreaInsets: UIEdgeInsets,
        horizontalRegular: Bool,
        verticalRegular: Bool,
        idiom: UIUserInterfaceIdiom,
        hinge: OneTapeDuoHingeStatus,
        hingeAngleRadians: Double?
    ) {
        guard size.width > 0, size.height > 0 else { return }
        let previousDisplay = policy.display
        let mappedIdiom: OneTapeDuoOrientationInput.Idiom = switch idiom {
        case .phone: .phone
        case .pad: .pad
        default: .other
        }
        let input = OneTapeDuoOrientationInput(
            idiom: mappedIdiom,
            size: size,
            horizontalRegular: horizontalRegular,
            verticalRegular: verticalRegular,
            hinge: hinge,
            hingeAngleRadians: hingeAngleRadians
        )
        let display = policy.update(with: input)

        let safeRect = CGRect(
            x: safeAreaInsets.left,
            y: safeAreaInsets.top,
            width: max(0, size.width - safeAreaInsets.left - safeAreaInsets.right),
            height: max(0, size.height - safeAreaInsets.top - safeAreaInsets.bottom)
        )
        let nextShape = OneTapeDuoWindowShape(
            size: size,
            safeArea: safeRect,
            horizontalRegular: horizontalRegular,
            verticalRegular: verticalRegular,
            display: display,
            hinge: hinge,
            hingeAngleRadians: hingeAngleRadians,
            isBook: policy.bookPosture.isBook
        )
        if nextShape != shape {
            shape = nextShape
        }

        if display != previousDisplay || lastRequestedMask != supportedInterfaceOrientations {
            syncWindowOrientation(window: window)
        }
    }

    private func syncWindowOrientation(window: UIWindow?) {
        let mask = supportedInterfaceOrientations
        lastRequestedMask = mask
        guard let window else { return }
        window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        guard let scene = window.windowScene else { return }

        // Only force a geometry update when the current interface orientation
        // falls outside the newly permitted mask (e.g., folding shut from landscape).
        let current = scene.effectiveGeometry.interfaceOrientation
        let currentMask = maskForOrientation(current)
        if currentMask.isEmpty || mask.intersection(currentMask).isEmpty {
            let preferred: UIInterfaceOrientationMask = switch policy.display {
            case .phone: .portrait
            case .front: current == .portraitUpsideDown ? .portraitUpsideDown : .portrait
            case .open: .all
            case .pad: .landscape
            }
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: preferred)) { _ in }
        }
    }

    private func uiMask(from mask: OneTapeDuoPolicy.OrientationMask) -> UIInterfaceOrientationMask {
        var result: UIInterfaceOrientationMask = []
        if mask.contains(.portrait) { result.insert(.portrait) }
        if mask.contains(.portraitUpsideDown) { result.insert(.portraitUpsideDown) }
        if mask.contains(.landscapeLeft) { result.insert(.landscapeLeft) }
        if mask.contains(.landscapeRight) { result.insert(.landscapeRight) }
        return result.isEmpty ? .portrait : result
    }

    private func maskForOrientation(_ orientation: UIInterfaceOrientation) -> UIInterfaceOrientationMask {
        switch orientation {
        case .portrait: .portrait
        case .portraitUpsideDown: .portraitUpsideDown
        case .landscapeLeft: .landscapeLeft
        case .landscapeRight: .landscapeRight
        default: []
        }
    }
}

/// Invisible UIKit bridge installed once at the root of `OneTapeRoot` to observe
/// window geometry, size-class traits, and live `UIHingeInteraction` updates on iOS 27.1+.
struct OneTapeDuoWindowObserver: UIViewRepresentable {
    func makeUIView(context: Context) -> ObserverView {
        ObserverView()
    }

    func updateUIView(_ uiView: ObserverView, context: Context) {
        uiView.publishCurrentShape()
    }

    static func dismantleUIView(_ uiView: ObserverView, coordinator: ()) {
        uiView.teardown()
    }

    final class ObserverView: UIView {
        private var hingeStatus: OneTapeDuoHingeStatus = .unavailable
        private var hingeAngle: Double?
        private var traitRegistration: UITraitChangeRegistration?
        private var hingeInteractionObject: UIInteraction?
        private var pendingPublishTask: Task<Void, Never>?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            isHidden = true
            backgroundColor = .clear
            installObservers()
        }

        required init?(coder: NSCoder) { nil }

        deinit {
            pendingPublishTask?.cancel()
        }

        func teardown() {
            pendingPublishTask?.cancel()
            pendingPublishTask = nil
            if let interaction = hingeInteractionObject {
                removeInteraction(interaction)
                hingeInteractionObject = nil
            }
            if let registration = traitRegistration {
                unregisterForTraitChanges(registration)
                traitRegistration = nil
            }
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            schedulePublish()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            schedulePublish()
        }

        override func safeAreaInsetsDidChange() {
            super.safeAreaInsetsDidChange()
            schedulePublish()
        }

        private func installObservers() {
            traitRegistration = registerForTraitChanges(
                [UITraitHorizontalSizeClass.self, UITraitVerticalSizeClass.self, UITraitUserInterfaceIdiom.self]
            ) { (self: ObserverView, _) in
                self.schedulePublish()
            }

            if #available(iOS 27.1, *) {
                let interaction = UIHingeInteraction { [weak self] _, update in
                    guard let self else { return }
                    if let hinge = update.hinge {
                        self.hingeStatus = Self.mapHingeStatus(hinge.status)
                        self.hingeAngle = Double(hinge.angle)
                    } else {
                        self.hingeStatus = .unavailable
                        self.hingeAngle = nil
                    }
                    self.schedulePublish()
                }
                addInteraction(interaction)
                hingeInteractionObject = interaction
            }
        }

        @available(iOS 27.1, *)
        private static func mapHingeStatus(_ status: UIHinge.Status) -> OneTapeDuoHingeStatus {
            switch status {
            case .unknown: .unknown
            case .closed: .closed
            case .partiallyOpen: .partiallyOpen
            case .fullyOpen: .fullyOpen
            @unknown default: .unknown
            }
        }

        private func schedulePublish() {
            pendingPublishTask?.cancel()
            pendingPublishTask = Task { @MainActor [weak self] in
                await Task.yield()
                guard !Task.isCancelled else { return }
                self?.publishCurrentShape()
            }
        }

        @MainActor
        func publishCurrentShape() {
            guard let window else { return }
            let traits = window.traitCollection
            OneTapeDuoOrientationCoordinator.shared.update(
                window: window,
                size: window.bounds.size,
                safeAreaInsets: window.safeAreaInsets,
                horizontalRegular: traits.horizontalSizeClass == .regular,
                verticalRegular: traits.verticalSizeClass == .regular,
                idiom: traits.userInterfaceIdiom,
                hinge: hingeStatus,
                hingeAngleRadians: hingeAngle
            )
        }
    }
}
