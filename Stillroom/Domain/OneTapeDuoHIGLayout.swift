import CoreGraphics
import SwiftUI

/// Pure business-rule geometry & visual helpers aligned with Apple's official
/// iPhone Duo Human Interface Guidelines (iOS 27.1+):
/// - Layout adapts to Size Classes, `ArrangementView`, `ReservedRegion` (`.division`
///   & `.occlusion`), and container margins — NEVER hardcoded device pixel coordinates
///   or raw hinge-angle thresholds.
/// - `DeviceHinge.angle` (`onHingeChange`) is reserved strictly for continuous physical
///   visual feedback (fold-crease shading and specular lighting), never layout switching.
struct OneTapeDuoReservedSnapshot: Equatable, Sendable {
    var divisionFrame: CGRect? = nil
    var divisionMargins: EdgeInsets = EdgeInsets()
    var isDivisionActive: Bool = false
    var occlusionFrames: [CGRect] = []
    var containerMargins: EdgeInsets = EdgeInsets()

    static let empty = Self()

    /// Computes leading and trailing horizontal padding required for a top hardware bar
    /// of height `barHeight` (positioned at `barTopY`) so no button collides with any
    /// live `.occlusion` hardware cutout (front camera / Dynamic Island) in any rotation.
    func topBarHorizontalAvoidance(
        in containerSize: CGSize,
        barTopY: CGFloat = 12,
        barHeight: CGFloat = 44,
        baseInset: CGFloat = 16,
        clearanceGap: CGFloat = 12
    ) -> (leading: CGFloat, trailing: CGFloat) {
        var leading = max(baseInset, containerMargins.leading)
        var trailing = max(baseInset, containerMargins.trailing)
        guard containerSize.width > 0 else { return (leading, trailing) }

        let barBand = CGRect(x: 0, y: barTopY - 4, width: containerSize.width, height: barHeight + 8)
        let midX = containerSize.width * 0.5

        for rect in occlusionFrames {
            guard rect.width > 0, rect.height > 0, rect.intersects(barBand) else { continue }
            if rect.midX < midX {
                leading = max(leading, rect.maxX + clearanceGap)
            } else {
                trailing = max(trailing, (containerSize.width - rect.minX) + clearanceGap)
            }
        }
        return (leading, trailing)
    }

    /// Returns safe interactive padding along the edge adjacent to an active `.division`
    /// folding crease so buttons and touch controls never enter the curved crease zone.
    func divisionEdgePadding(
        for axis: Axis,
        isFirstPane: Bool,
        minimumEdgeInset: CGFloat = 12
    ) -> CGFloat {
        guard isDivisionActive else { return minimumEdgeInset }
        switch axis {
        case .horizontal:
            let margin = isFirstPane ? divisionMargins.leading : divisionMargins.trailing
            return max(minimumEdgeInset, margin + 8)
        case .vertical:
            let margin = isFirstPane ? divisionMargins.top : divisionMargins.bottom
            return max(minimumEdgeInset, margin + 8)
        }
    }

    /// Maps live continuous physical hinge angle (`0 .. π` radians) to a smooth
    /// `[0, 1]` crease-shading factor strictly for visual lighting (never layout):
    /// - `≥ 174°` (flat open) -> `0.0` (whisper-quiet anodized seam)
    /// - `174° → 95°` (book / tabletop flex) -> smoothly deepens to `1.0`.
    static func continuousFoldShadeFactor(
        angleRadians: Double?,
        status: OneTapeDuoHingeStatus
    ) -> Double {
        guard status == .partiallyOpen,
              let rad = angleRadians,
              rad.isFinite else { return 0.0 }
        let degrees = rad * 180.0 / .pi
        let flatDeg = 174.0
        let deepDeg = 95.0
        let t = min(1.0, max(0.0, (flatDeg - degrees) / (flatDeg - deepDeg)))
        // Smoothstep ease so subtle hand tremors near 180° never flicker shadow intensity.
        return t * t * (3.0 - 2.0 * t)
    }
}

/// Captures iOS 27.1+ `GeometryProxy.reservedRegions` and container margins cleanly
/// while degrading gracefully to `.empty` on iOS 18–27.0.
enum OneTapeDuoReservedRegionReader {
    static func snapshot(from proxy: GeometryProxy) -> OneTapeDuoReservedSnapshot {
        #if compiler(>=6.0)
        if #available(iOS 27.1, *) {
            let divisions = proxy.reservedRegions(kind: .division, options: [.includeInactive])
            let primaryDivision = divisions.first(where: \.isActive) ?? divisions.first
            let occlusions = proxy.reservedRegions(kind: .occlusion).filter(\.isActive).map(\.frame)
            let margins = proxy.contentMargins(for: .container, edges: .all)
            return OneTapeDuoReservedSnapshot(
                divisionFrame: primaryDivision?.frame,
                divisionMargins: primaryDivision?.margins ?? EdgeInsets(),
                isDivisionActive: primaryDivision?.isActive ?? false,
                occlusionFrames: occlusions,
                containerMargins: margins
            )
        }
        #endif
        return .empty
    }
}

/// Shared 3D machined recessed bay bezel matching `OneTapeBodyMoldOverlay` so
/// dynamic `ArrangementView` panes frame cassette bays and companion troughs
/// seamlessly at any window size or aspect ratio.
struct OneTapeRecessedBayBevelOverlay: View {
    let cornerRadius: CGFloat
    let isDarkShell: Bool

    var body: some View {
        ZStack {
            // Outer stepped molding lip: top-left shadow, bottom-right catch light
            RoundedRectangle(cornerRadius: cornerRadius + 2.2, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            .black.opacity(isDarkShell ? 0.58 : 0.28),
                            .black.opacity(isDarkShell ? 0.30 : 0.14),
                            .white.opacity(isDarkShell ? 0.18 : 0.56)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2.2
                )
                .padding(-2.2)

            // Tight dark seat rim directly where the recessed chamber meets the body shell
            RoundedRectangle(cornerRadius: cornerRadius + 0.5, style: .continuous)
                .strokeBorder(.black.opacity(isDarkShell ? 0.76 : 0.48), lineWidth: 1.3)
                .padding(-0.5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Fluid outer housing rim highlight & subtle perimeter curvature shading that
/// adapts to any container size (iPhone Duo Wide, Upright, Book, iPad, Stage Manager).
struct OneTapeFluidChassisRimOverlay: View {
    let cornerRadius: CGFloat
    let isDarkShell: Bool
    var tilt: CGSize = OneTapeTiltMonitor.restingTilt

    var body: some View {
        GeometryReader { proxy in
            let rect = CGRect(origin: .zero, size: proxy.size)
            let lightX = 0.25 + Double(tilt.width) * 0.28
            let lightY = 0.12 + Double(tilt.height) * 0.20
            let highlightAlpha = isDarkShell ? 0.28 : 0.62
            let shadowAlpha = isDarkShell ? 0.58 : 0.26

            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(isDarkShell ? 0.22 : 0.10), location: 0.0),
                        .init(color: .clear, location: 0.045),
                        .init(color: .clear, location: 0.955),
                        .init(color: .black.opacity(isDarkShell ? 0.28 : 0.13), location: 1.0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )

                RoundedRectangle(cornerRadius: max(4, cornerRadius - 1.3), style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            stops: [
                                .init(color: .white.opacity(highlightAlpha), location: 0.0),
                                .init(color: .white.opacity(highlightAlpha * 0.18), location: 0.38),
                                .init(color: .black.opacity(shadowAlpha), location: 0.78),
                                .init(color: .white.opacity(highlightAlpha * 0.28), location: 1.0)
                            ],
                            startPoint: UnitPoint(x: lightX, y: lightY),
                            endPoint: UnitPoint(x: 1 - lightX, y: 1 - lightY)
                        ),
                        lineWidth: 1.6
                    )
                    .padding(1.3)

                RoundedRectangle(cornerRadius: max(2, cornerRadius - 3.6), style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                .black.opacity(isDarkShell ? 0.22 : 0.10),
                                .white.opacity(isDarkShell ? 0.08 : 0.28)
                            ],
                            startPoint: .topTrailing,
                            endPoint: .bottomLeading
                        ),
                        lineWidth: 0.7
                    )
                    .padding(3.6)
            }
            .frame(width: rect.width, height: rect.height)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
