import SwiftUI

/// Camera framing parameters that smoothly zoom and pan the authoritative
/// `393×852` player canvas into the upper studio viewport during Cassette 1.0.8
/// style touch-to-customise editing.
struct OneTapeCustomiseCameraPose: Equatable, Sendable {
    let scale: CGFloat
    let offsetX: CGFloat
    let offsetY: CGFloat
    /// Whether the zoomed chassis extends beyond the upper stage floor and
    /// benefits from a soft feathered vignette into the pure-black tray below.
    let usesBottomFeather: Bool

    static let resting = Self(scale: 1, offsetX: 0, offsetY: 0, usesBottomFeather: false)

    /// Height fraction reserved for the live camera viewport above the bottom picker tray.
    static let stageHeightFraction: CGFloat = 0.625

    static func resolve(
        for tab: OneTapeCustomizationTab?,
        windowSize: CGSize,
        safeTop: CGFloat
    ) -> Self {
        guard let tab else { return .resting }
        let canvasW: CGFloat = 393
        let canvasH: CGFloat = 852
        let baseScale = max(0.01, min(windowSize.width / canvasW, windowSize.height / canvasH))
        let stageHeight = windowSize.height * stageHeightFraction
        let topClearance = max(safeTop, 52)
        let usableStageH = max(160, stageHeight - topClearance)

        // Target focus point in 393×852 design coordinates, relative zoom, and
        // vertical placement inside the upper studio stage.
        let focus: CGPoint
        let zoom: CGFloat
        let targetY: CGFloat
        let feather: Bool

        switch tab {
        case .tape:
            focus = CGPoint(x: 196.5, y: 345.0)
            let fitZoom = (usableStageH - 18) / (553.8 * baseScale)
            zoom = min(0.86, max(0.68, fitZoom))
            targetY = topClearance + usableStageH * 0.49
            feather = true

        case .print:
            focus = CGPoint(x: 196.5, y: 345.0)
            zoom = 1.03
            targetY = stageHeight * 0.49
            feather = true

        case .reel:
            // Midpoint of canonical portrait supply (212.3, 229.1) & takeup (212.3, 461.3).
            focus = CGPoint(x: 212.3, y: 345.2)
            zoom = 1.24
            targetY = stageHeight * 0.49
            feather = true

        case .body:
            focus = CGPoint(x: 196.5, y: 426.0)
            let fitZoom = (usableStageH - 22) / (canvasH * baseScale)
            zoom = min(0.62, max(0.46, fitZoom))
            targetY = topClearance + usableStageH * 0.50
            feather = false

        case .screen:
            // LCD frame is x: 100.33...364.72 (mid 232.5), y: 651.12...816.75 (mid 733.9).
            // Slightly left-biased focus keeps the chassis bleeding smoothly off both
            // horizontal edges so no abrupt vertical bezel slice appears while zoomed.
            focus = CGPoint(x: 220.0, y: 720.0)
            zoom = 1.24
            targetY = topClearance + usableStageH * 0.58
            feather = true
        }

        let totalScale = baseScale * zoom
        let offsetX = -(focus.x - canvasW / 2) * totalScale
        let offsetY = targetY - windowSize.height / 2 - (focus.y - canvasH / 2) * totalScale
        return Self(scale: zoom, offsetX: offsetX, offsetY: offsetY, usesBottomFeather: feather)
    }
}

/// Interactive hardware part overlay rendered directly inside the `393×852`
/// player canvas during touch-to-customise mode so tap targets stay pixel-locked
/// across every camera zoom and pan pose.
struct OneTapeCanvasCustomiseHotspots: View {
    let activeTab: OneTapeCustomizationTab
    let reducedMotion: Bool
    let onSelectTab: (OneTapeCustomizationTab) -> Void

    @State private var pulseTab: OneTapeCustomizationTab?
    @State private var pulseTask: Task<Void, Never>?

    private let accent = Color(red: 0.96, green: 0.54, blue: 0.22)
    private let cassetteRect = OneTapeCassettePocketMask.openingFrame
    private let lcdRect = CGRect(x: 100.33, y: 651.12, width: 264.39, height: 165.63)
    private let supplyCenter = CGPoint(
        x: OneTapeCassetteStandard.portraitSupplyCenter.x + 8.33,
        y: OneTapeCassetteStandard.portraitSupplyCenter.y + 57.33
    )
    private let takeupCenter = CGPoint(
        x: OneTapeCassetteStandard.portraitTakeupCenter.x + 8.33,
        y: OneTapeCassetteStandard.portraitTakeupCenter.y + 57.33
    )

    var body: some View {
        ZStack(alignment: .topLeading) {
            // 1. Outer chassis -> Body tab
            Color.clear
                .frame(width: 393, height: 852)
                .contentShape(Rectangle())
                .onTapGesture { trigger(.body) }
                .overlay {
                    if pulseTab == .body {
                        RoundedRectangle(cornerRadius: 59, style: .continuous)
                            .strokeBorder(accent.opacity(0.65), lineWidth: 2.5)
                            .padding(2)
                            .allowsHitTesting(false)
                    }
                }

            // 2. Cassette shell -> Tape (or toggles to Print when already on Tape)
            RoundedRectangle(cornerRadius: 19.12, style: .continuous)
                .fill(Color.clear)
                .contentShape(RoundedRectangle(cornerRadius: 19.12, style: .continuous))
                .overlay {
                    if pulseTab == .tape || pulseTab == .print {
                        RoundedRectangle(cornerRadius: 19.12, style: .continuous)
                            .strokeBorder(accent.opacity(0.82), lineWidth: 2.2)
                            .shadow(color: accent.opacity(0.45), radius: 8)
                            .allowsHitTesting(false)
                    }
                }
                .frame(width: cassetteRect.width, height: cassetteRect.height)
                .offset(x: cassetteRect.minX, y: cassetteRect.minY)
                .onTapGesture {
                    trigger(activeTab == .tape ? .print : .tape)
                }

            // 3. Twin reel hubs -> Reel tab
            ForEach([supplyCenter, takeupCenter], id: \.y) { center in
                Circle()
                    .fill(Color.clear)
                    .frame(width: 96, height: 96)
                    .contentShape(Circle())
                    .overlay {
                        if pulseTab == .reel {
                            Circle()
                                .strokeBorder(accent.opacity(0.88), lineWidth: 2.2)
                                .shadow(color: accent.opacity(0.45), radius: 8)
                                .allowsHitTesting(false)
                        }
                    }
                    .position(center)
                    .onTapGesture { trigger(.reel) }
            }

            // 4. LCD screen -> Screen tab
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.clear)
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay {
                    if pulseTab == .screen {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(accent.opacity(0.88), lineWidth: 2.2)
                            .shadow(color: accent.opacity(0.5), radius: 8)
                            .allowsHitTesting(false)
                    }
                }
                .frame(width: lcdRect.width, height: lcdRect.height)
                .offset(x: lcdRect.minX, y: lcdRect.minY)
                .onTapGesture { trigger(.screen) }
        }
        .frame(width: 393, height: 852, alignment: .topLeading)
        .onDisappear {
            pulseTask?.cancel()
            pulseTask = nil
        }
        .accessibilityHidden(true)
    }

    private func trigger(_ tab: OneTapeCustomizationTab) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.68)
        onSelectTab(tab)
        pulseTask?.cancel()
        withAnimation(reducedMotion ? nil : .easeOut(duration: 0.12)) {
            pulseTab = tab
        }
        pulseTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            withAnimation(reducedMotion ? nil : .easeOut(duration: 0.22)) {
                pulseTab = nil
            }
        }
    }
}
