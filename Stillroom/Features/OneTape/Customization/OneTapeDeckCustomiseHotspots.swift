import SwiftUI
import UIKit

/// Transparent hardware-aligned touch overlay active while the customization sheet
/// is open. Lets the user tap exposed deck parts directly (body bezel, cassette
/// rim, or LCD) to switch customization tabs with subtle contour feedback.
struct OneTapeDeckCustomiseHotspots: View {
    let activeTab: OneTapeCustomizationTab
    let onSelectTab: (OneTapeCustomizationTab) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var highlightedZone: OneTapeCustomizationTab?
    @State private var highlightTask: Task<Void, Never>?

    private let canvas = CGSize(width: 393, height: 852)
    private let cassetteRect = OneTapeCassettePocketMask.openingFrame
    private let lcdRect = CGRect(x: 100.33, y: 651.12, width: 264.39, height: 165.63)
    private let highlightColor = Color(red: 0.96, green: 0.54, blue: 0.22)

    var body: some View {
        GeometryReader { proxy in
            let scale = max(0.01, min(proxy.size.width / canvas.width,
                                      proxy.size.height / canvas.height))
            ZStack(alignment: .topLeading) {
                // 1. Body chassis hotspot (outer shell around cassette & LCD).
                Color.clear
                    .frame(width: canvas.width, height: canvas.height)
                    .contentShape(Rectangle())
                    .onTapGesture { trigger(.body) }
                    .overlay {
                        if highlightedZone == .body {
                            RoundedRectangle(cornerRadius: 56, style: .continuous)
                                .strokeBorder(highlightColor.opacity(0.68), lineWidth: 2.2)
                                .padding(3)
                                .allowsHitTesting(false)
                        }
                    }

                // 2. Exposed cassette compartment rim -> Tape (re-tapping toggles Print).
                RoundedRectangle(cornerRadius: 19.12, style: .continuous)
                    .fill(Color.clear)
                    .contentShape(RoundedRectangle(cornerRadius: 19.12, style: .continuous))
                    .overlay {
                        if highlightedZone == .tape || highlightedZone == .print {
                            RoundedRectangle(cornerRadius: 19.12, style: .continuous)
                                .strokeBorder(highlightColor.opacity(0.85), lineWidth: 2.2)
                                .shadow(color: highlightColor.opacity(0.45), radius: 8)
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(width: cassetteRect.width, height: cassetteRect.height)
                    .offset(x: cassetteRect.minX, y: cassetteRect.minY)
                    .onTapGesture {
                        let next: OneTapeCustomizationTab = activeTab == .tape ? .print : .tape
                        trigger(next)
                    }

                // 3. Exposed LCD screen -> Screen tab.
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.clear)
                    .contentShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .overlay {
                        if highlightedZone == .screen {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .strokeBorder(highlightColor.opacity(0.9), lineWidth: 2.2)
                                .shadow(color: highlightColor.opacity(0.5), radius: 8)
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(width: lcdRect.width, height: lcdRect.height)
                    .offset(x: lcdRect.minX, y: lcdRect.minY)
                    .onTapGesture { trigger(.screen) }
            }
            .frame(width: canvas.width, height: canvas.height)
            .scaleEffect(scale)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .ignoresSafeArea(.container)
        .onDisappear {
            highlightTask?.cancel()
            highlightTask = nil
        }
        .accessibilityHidden(true)
    }

    private func trigger(_ tab: OneTapeCustomizationTab) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.7)
        onSelectTab(tab)
        highlightTask?.cancel()
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.12)) {
            highlightedZone = tab
        }
        highlightTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(340))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
                highlightedZone = nil
            }
        }
    }
}

/// Interactive touch regions overlaid on the horizontal cassette preview inside
/// `OneTapeCustomizationView` (tapping reel hubs -> `.reel`, center label -> `.print`,
/// shell edges -> `.tape`).
struct OneTapePreviewTouchZones: View {
    let activeTab: OneTapeCustomizationTab
    let onSelectTab: (OneTapeCustomizationTab) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulseTarget: OneTapeCustomizationTab?
    @State private var pulseTask: Task<Void, Never>?

    private let accent = Color(red: 0.96, green: 0.54, blue: 0.22)

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let hubSize = min(w * 0.20, h * 0.36)

            ZStack {
                // Outer cassette shell tap -> Tape (or Print if already on Tape).
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture {
                        trigger(activeTab == .tape ? .print : .tape)
                    }

                // Center upper label zone -> Print tab.
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.clear)
                    .overlay {
                        if pulseTarget == .print {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(accent.opacity(0.75), lineWidth: 1.5)
                        }
                    }
                    .frame(width: w * 0.56, height: h * 0.28)
                    .offset(y: -h * 0.24)
                    .contentShape(Rectangle())
                    .onTapGesture { trigger(.print) }

                // Twin reel hub zones -> Reel tab.
                HStack(spacing: w * 0.14) {
                    reelHubZone(diameter: hubSize)
                    reelHubZone(diameter: hubSize)
                }
                .offset(y: h * 0.04)
            }
        }
        .onDisappear {
            pulseTask?.cancel()
            pulseTask = nil
        }
        .accessibilityHidden(true)
    }

    private func reelHubZone(diameter: CGFloat) -> some View {
        Circle()
            .fill(Color.clear)
            .overlay {
                if pulseTarget == .reel {
                    Circle().strokeBorder(accent.opacity(0.85), lineWidth: 1.8)
                }
            }
            .frame(width: max(44, diameter), height: max(44, diameter))
            .contentShape(Circle())
            .onTapGesture { trigger(.reel) }
    }

    private func trigger(_ tab: OneTapeCustomizationTab) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
        onSelectTab(tab)
        pulseTask?.cancel()
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.12)) {
            pulseTarget = tab
        }
        pulseTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(320))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.20)) {
                pulseTarget = nil
            }
        }
    }
}
