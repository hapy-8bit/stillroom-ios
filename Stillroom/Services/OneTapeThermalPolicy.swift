import Combine
import Foundation

/// Central thermal and low-power budget policy shared by visual display loops
/// (reels, Metal body shaders, obsidian LCD instruments). Keeps normal playback
/// cool and responsive without coupling display views to playback state.
@MainActor
final class OneTapeThermalPolicy: ObservableObject {
    static let shared = OneTapeThermalPolicy()

    @Published private(set) var isLowPowerMode: Bool
    @Published private(set) var thermalState: ProcessInfo.ThermalState

    private var observers: [NSObjectProtocol] = []

    var isConstrained: Bool {
        isLowPowerMode || thermalState == .serious || thermalState == .critical
    }

    /// Adaptive frame interval for cassette reel rotation. Normal 1x playback turns
    /// slowly (~1 rad/s) so 30fps looks identical while cutting SwiftUI work in half;
    /// fast wind / track step stays 60fps to prevent gear-tooth aliasing.
    func reelFrameInterval(rate: Double) -> TimeInterval {
        if abs(rate) > 1.5 {
            return isConstrained ? (1.0 / 40.0) : (1.0 / 60.0)
        }
        return isConstrained ? (1.0 / 20.0) : (1.0 / 30.0)
    }

    /// Adaptive frame interval for dark-glass instruments and reflective-LCD companions.
    func screenFrameInterval(for style: OneTapeAppearance.ScreenStyle) -> TimeInterval {
        switch style.resolvedStyle {
        case .name:
            return isConstrained ? (1.0 / 15.0) : (1.0 / 24.0)
        case .listener, .cat:
            return isConstrained ? (1.0 / 20.0) : (1.0 / 30.0)
        case .meters, .dunes:
            return isConstrained ? (1.0 / 24.0) : (1.0 / 36.0)
        default:
            return isConstrained ? (1.0 / 30.0) : (1.0 / 48.0)
        }
    }

    /// Preferred `CADisplayLink` FPS range for animated Metal body surfaces.
    var metalBodyPreferredFPS: (min: Float, max: Float, preferred: Float) {
        if thermalState == .critical { return (15, 20, 15) }
        if isConstrained { return (15, 24, 20) }
        return (20, 30, 30)
    }

    private init() {
        let info = ProcessInfo.processInfo
        isLowPowerMode = info.isLowPowerModeEnabled
        thermalState = info.thermalState
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        })
        observers.append(center.addObserver(
            forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        })
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    private func refresh() {
        let info = ProcessInfo.processInfo
        isLowPowerMode = info.isLowPowerModeEnabled
        thermalState = info.thermalState
    }
}
