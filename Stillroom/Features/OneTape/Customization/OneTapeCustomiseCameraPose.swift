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
        safeTop: CGFloat,
        form: OneTapePlayerForm = .phone
    ) -> Self {
        guard let tab else { return .resting }
        let canvasW: CGFloat = form.canvas.width
        let canvasH: CGFloat = form.canvas.height
        let baseScale = max(0.01, min(windowSize.width / canvasW, windowSize.height / canvasH))
        let stageHeight = windowSize.height * stageHeightFraction
        let topClearance = max(safeTop, 40)
        let usableStageH = max(140, stageHeight - topClearance)

        let pocket = form.pocketFrame
        let focus: CGPoint
        let zoom: CGFloat
        let targetY: CGFloat
        let feather: Bool

        switch tab {
        case .tape:
            focus = CGPoint(x: pocket.midX, y: pocket.midY)
            let fitZoom = (usableStageH - 18) / (pocket.height * baseScale)
            zoom = min(0.86, max(0.62, fitZoom))
            targetY = topClearance + usableStageH * 0.49
            feather = true

        case .print:
            focus = CGPoint(x: pocket.midX, y: pocket.midY)
            zoom = form.isDuoFront ? 0.92 : 1.03
            targetY = stageHeight * 0.49
            feather = true

        case .reel:
            focus = CGPoint(
                x: (form.supplyHub.x + form.takeupHub.x) * 0.5,
                y: (form.supplyHub.y + form.takeupHub.y) * 0.5
            )
            zoom = form.isDuoFront ? 1.12 : 1.24
            targetY = stageHeight * 0.49
            feather = true

        case .body:
            focus = CGPoint(x: canvasW / 2, y: canvasH / 2)
            let fitZoom = (usableStageH - 22) / (canvasH * baseScale)
            zoom = min(0.66, max(0.46, fitZoom))
            targetY = topClearance + usableStageH * 0.50
            feather = false

        case .screen:
            if let lcd = form.lcdFrame {
                focus = CGPoint(x: lcd.midX - 12.5, y: lcd.midY - 13.9)
                zoom = 1.24
                targetY = topClearance + usableStageH * 0.58
                feather = true
            } else {
                focus = CGPoint(x: canvasW / 2, y: canvasH / 2)
                let fitZoom = (usableStageH - 22) / (canvasH * baseScale)
                zoom = min(0.66, max(0.46, fitZoom))
                targetY = topClearance + usableStageH * 0.50
                feather = false
            }
        }

        let totalScale = baseScale * zoom
        let offsetX = -(focus.x - canvasW / 2) * totalScale
        let offsetY = targetY - windowSize.height / 2 - (focus.y - canvasH / 2) * totalScale
        return Self(scale: zoom, offsetX: offsetX, offsetY: offsetY, usesBottomFeather: feather)
    }
}

/// Interactive hardware part overlay rendered directly inside the active
/// player canvas (`393×852` or `466×678` on Duo cover screen) during
/// touch-to-customise mode so tap targets stay pixel-locked across camera poses.
struct OneTapeCanvasCustomiseHotspots: View {
    let activeTab: OneTapeCustomizationTab
    let reducedMotion: Bool
    var form: OneTapePlayerForm = .phone
    let onSelectTab: (OneTapeCustomizationTab) -> Void

    @State private var pulseTab: OneTapeCustomizationTab?
    @State private var pulseTask: Task<Void, Never>?

    private let accent = Color(red: 0.96, green: 0.54, blue: 0.22)
    private var cassetteRect: CGRect { form.pocketFrame }
    private var lcdRect: CGRect? { form.lcdFrame }
    private var supplyCenter: CGPoint { form.supplyHub }
    private var takeupCenter: CGPoint { form.takeupHub }

    private var chassisShape: UnevenRoundedRectangle {
        let r = form.cornerRadii
        return UnevenRoundedRectangle(
            topLeadingRadius: r.topLeading,
            bottomLeadingRadius: r.bottomLeading,
            bottomTrailingRadius: r.bottomTrailing,
            topTrailingRadius: r.topTrailing,
            style: .continuous
        )
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // 1. Outer chassis -> Body tab
            Color.clear
                .frame(width: form.canvas.width, height: form.canvas.height)
                .contentShape(Rectangle())
                .onTapGesture { trigger(.body) }
                .overlay {
                    if pulseTab == .body {
                        chassisShape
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

            // 4. LCD screen -> Screen tab (when present on chassis)
            if let lcdRect {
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
        }
        .frame(width: form.canvas.width, height: form.canvas.height, alignment: .topLeading)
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
