import SwiftUI

/// Recessed mechanical top control rail mounted above the cassette bay on the
/// unfolded iPhone Duo right-half deck (`OneTapePlayerForm.duoSplitRight`),
/// inspired by the `tape · tape` Surface Duo hardware deck:
/// 3-digit rolling odometer counter, red-orange active LED, eject key, signature
/// orange accent customise key, and top-right flip/settings micro controls.
struct OneTapeDuoDeckTopRail: View {
    let positionSeconds: TimeInterval
    let isPlaying: Bool
    let isDoorOpen: Bool
    var isLoadingSwap: Bool = false
    let isCustomizing: Bool
    let isTapeFlipped: Bool
    let supportsFlip: Bool
    let isLightChassis: Bool
    var form: OneTapePlayerForm = .duoUnibodyWide
    var fluidMode: Bool = false
    var settingsOnLeading: Bool = false
    var settingsColumnWidth: CGFloat = 58
    let onEject: () -> Void
    let onAccentCustomise: () -> Void
    let onFlipTape: () -> Void
    let onSettings: () -> Void

    private var counterDigits: [Int] {
        let count = isLoadingSwap ? 0 : (max(0, Int(positionSeconds.rounded(.down))) % 1000)
        return [count / 100, (count / 10) % 10, count % 10]
    }

    private var activeLED: Bool {
        isPlaying && !isLoadingSwap
    }

    var body: some View {
        if fluidMode {
            fluidRailBody
        } else {
            ZStack(alignment: .topLeading) {
                // Left strip aligned cleanly above the cassette pocket
                HStack(spacing: 12) {
                    odometerCounter
                    statusLED
                    Spacer(minLength: 4)
                    ejectButton
                    orangeAccentButton
                    if supportsFlip {
                        flipMicroButton
                    }
                }
                .frame(width: form.pocketFrame.width, height: 42)
                .offset(x: form.pocketFrame.minX, y: 14)

                // Aligned directly above the right-column transport keys
                settingsMicroButton
                    .position(x: form.transportCenterX, y: 35)
            }
            .frame(width: form.canvas.width, height: 64, alignment: .topLeading)
        }
    }

    /// Fluid responsive rail for Apple `ArrangementView` panes: keeps settings aligned
    /// over the outer transport column (away from the fold) and balances odometer,
    /// active LED, eject, orange customise & flip across any pane width.
    private var fluidRailBody: some View {
        HStack(spacing: 14) {
            if settingsOnLeading {
                settingsMicroButton
                    .frame(width: settingsColumnWidth, alignment: .center)
            }

            HStack(spacing: 10) {
                odometerCounter
                statusLED
                Spacer(minLength: 4)
                ejectButton
                orangeAccentButton
                if supportsFlip {
                    flipMicroButton
                }
            }
            .frame(maxWidth: .infinity)

            if !settingsOnLeading {
                settingsMicroButton
                    .frame(width: settingsColumnWidth, alignment: .center)
            }
        }
        .frame(height: 42)
    }

    // MARK: - 3-Digit Mechanical Odometer

    private var odometerCounter: some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { index in
                ZStack {
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color(white: 0.04), location: 0.0),
                                    .init(color: Color(white: 0.16), location: 0.45),
                                    .init(color: Color(white: 0.11), location: 0.72),
                                    .init(color: Color(white: 0.03), location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    Text("\(counterDigits[index])")
                        .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(white: 0.92))
                        .contentTransition(.numericText())
                        .animation(.easeOut(duration: 0.18), value: counterDigits[index])
                }
                .frame(width: 19, height: 24)
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.black.opacity(0.62))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(.white.opacity(isLightChassis ? 0.35 : 0.14), lineWidth: 0.8)
                )
        )
        .accessibilityLabel("磁带计数器 \(counterDigits[0])\(counterDigits[1])\(counterDigits[2])")
        .accessibilityIdentifier("duoDeck.counter")
    }

    // MARK: - Active Play LED

    private var statusLED: some View {
        ZStack {
            Circle()
                .fill(Color.black.opacity(0.68))
                .frame(width: 14, height: 14)
                .overlay(
                    Circle().strokeBorder(.white.opacity(isLightChassis ? 0.36 : 0.16), lineWidth: 0.75)
                )

            Circle()
                .fill(activeLED ? Color(red: 0.98, green: 0.32, blue: 0.16) : Color(white: 0.28))
                .frame(width: 7.5, height: 7.5)
                .shadow(
                    color: activeLED ? Color(red: 1.0, green: 0.36, blue: 0.18).opacity(0.92) : .clear,
                    radius: activeLED ? 5 : 0
                )
        }
        .animation(.easeInOut(duration: 0.22), value: activeLED)
        .accessibilityHidden(true)
    }

    // MARK: - Tactile Hardware Buttons

    private var ejectButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.78)
            onEject()
        } label: {
            Image(systemName: "eject.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isDoorOpen ? Color(red: 0.96, green: 0.48, blue: 0.18) : hardwareInk)
                .frame(width: 38, height: 28)
                .background(hardwareKeyFill(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isDoorOpen ? "关闭玻璃仓门" : "打开玻璃仓门")
        .accessibilityIdentifier("duoDeck.eject")
    }

    private var orangeAccentButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.82)
            onAccentCustomise()
        } label: {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.98, green: 0.46, blue: 0.18),
                                Color(red: 0.84, green: 0.30, blue: 0.10)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        Circle().strokeBorder(.white.opacity(isCustomizing ? 0.85 : 0.28), lineWidth: isCustomizing ? 1.8 : 0.9)
                    )
                    .shadow(color: .black.opacity(0.38), radius: 3, y: 2)

                Image(systemName: isCustomizing ? "checkmark" : "slider.horizontal.3")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 29, height: 29)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isCustomizing ? "完成自定义" : "自定义机身与外观")
        .accessibilityIdentifier("duoDeck.customise")
    }

    private var flipMicroButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.7)
            onFlipTape()
        } label: {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(isTapeFlipped ? Color(red: 0.96, green: 0.48, blue: 0.18) : hardwareInk)
                .frame(width: 30, height: 28)
                .background(hardwareKeyFill(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isTapeFlipped ? "翻回磁带正面" : "翻转磁带看 B 面")
        .accessibilityIdentifier("duoDeck.flip")
    }

    private var settingsMicroButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
            onSettings()
        } label: {
            ZStack {
                Image(systemName: "hexagon").font(.system(size: 16, weight: .medium))
                Circle().stroke(lineWidth: 1.3).frame(width: 6.5, height: 6.5)
            }
            .foregroundStyle(hardwareInk)
            .frame(width: 32, height: 32)
            .background(hardwareKeyFill(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("设置")
        .accessibilityIdentifier("duoDeck.settings")
    }

    private var hardwareInk: Color {
        isLightChassis ? Color(white: 0.18) : Color(white: 0.86)
    }

    @ViewBuilder
    private func hardwareKeyFill(cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(
                LinearGradient(
                    colors: isLightChassis
                        ? [Color(white: 0.94), Color(white: 0.82)]
                        : [Color(white: 0.22), Color(white: 0.12)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(.white.opacity(isLightChassis ? 0.65 : 0.16), lineWidth: 0.75)
            )
            .shadow(color: .black.opacity(isLightChassis ? 0.16 : 0.42), radius: 3, y: 1.5)
    }
}
