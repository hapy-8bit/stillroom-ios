import SwiftUI

/// Three floating Liquid Glass circular transport buttons for the unfolded
/// iPhone Duo deck, matching Cassette 1.0.5 `DuoOpenPlayControls` (52×52 circles,
/// 8pt spacing, previous / play-pause / next).
struct OneTapeDuoOpenPlayControls: View {
    let isPlaying: Bool
    let hasTrack: Bool
    let isLightBoard: Bool
    let onTransport: (OneTapeTransportAction) -> Void
    let onPlayPressBegan: () -> Void

    private let buttonDiameter: CGFloat = 52

    private var symbolColor: Color {
        isLightBoard ? Color(white: 0.14) : Color(white: 0.90)
    }

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                GlassEffectContainer(spacing: 8) {
                    buttonRow
                }
            } else {
                buttonRow
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("duoOpen.playControls")
    }

    private var buttonRow: some View {
        HStack(spacing: 8) {
            glassCircleButton(
                systemName: "backward.end.fill",
                label: "上一首",
                identifier: "duoOpen.previous",
                action: { onTransport(.previous) }
            )

            glassCircleButton(
                systemName: isPlaying ? "pause.fill" : "play.fill",
                label: isPlaying ? "暂停" : "播放",
                identifier: "duoOpen.play",
                action: {
                    onPlayPressBegan()
                    onTransport(.play)
                }
            )

            glassCircleButton(
                systemName: "forward.end.fill",
                label: "下一首",
                identifier: "duoOpen.next",
                action: { onTransport(.next) }
            )
        }
    }

    @ViewBuilder
    private func glassCircleButton(
        systemName: String,
        label: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        let base = Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.78)
            action()
        } label: {
            Image(systemName: systemName)
                .font(.title3.weight(.semibold))
                .foregroundStyle(symbolColor.opacity(hasTrack ? 0.92 : 0.65))
                .frame(width: buttonDiameter, height: buttonDiameter)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)

        if #available(iOS 26.0, *) {
            base
                .glassEffect(.regular.interactive(), in: Circle())
                .accessibilityLabel(label)
                .accessibilityIdentifier(identifier)
        } else {
            base
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.8))
                .accessibilityLabel(label)
                .accessibilityIdentifier(identifier)
        }
    }
}
