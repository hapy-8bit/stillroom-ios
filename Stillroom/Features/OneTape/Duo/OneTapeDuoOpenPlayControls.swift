import SwiftUI

/// Horizontal machined hardware transport control bar for the unfolded iPhone Duo
/// deck. Delegates every touch directly to the shared `OneTapeTransportKey` and
/// authoritative playback state — never duplicates timers or audio state.
struct OneTapeDuoOpenPlayControls: View {
    let appearance: OneTapeAppearance
    let readout: OneTapePlaybackReadout
    var artworkColor: OneTapeTransportMaterial.RGB? = nil
    let playbackMode: OneTapePlaybackMode
    let trackChangeMotionRate: Double?
    let onTransport: (OneTapeTransportAction) -> Void
    let onBeginWind: (Int) -> Void
    let onEndWind: (Bool) -> Void
    let onPlaybackMode: () -> Void
    let onPlayPressBegan: () -> Void
    let onToggleGlass: () -> Void

    @State private var windingDirection = 0

    private var playKeyEngaged: Bool {
        readout.isPlaying || readout.isPreparing || trackChangeMotionRate != nil
    }

    private var isLightBoard: Bool {
        appearance.duoBoardColor.isLightBoard
    }

    var body: some View {
        HStack(spacing: 18) {
            OneTapePlaybackModeKey(
                mode: playbackMode,
                appearance: appearance,
                artworkColor: artworkColor,
                hitDiameter: 44,
                quarterTurns: 0,
                action: onPlaybackMode
            )

            transportKey(.previous)
            transportKey(.play)
            transportKey(.next)

            Button(action: onToggleGlass) {
                VStack(spacing: 3) {
                    Image(systemName: appearance.glassOpen ? "rectangle.inset.filled" : "rectangle.dashed")
                        .font(.system(size: 13, weight: .semibold))
                    Text(appearance.glassOpen ? "合盖" : "开盖")
                        .font(.system(size: 9, weight: .semibold))
                }
                .foregroundStyle(isLightBoard ? Color.black.opacity(0.75) : Color.white.opacity(0.82))
                .frame(width: 44, height: 44)
                .background(
                    Circle().fill(isLightBoard ? Color.black.opacity(0.08) : Color.white.opacity(0.08))
                )
                .overlay(
                    Circle().strokeBorder(isLightBoard ? Color.black.opacity(0.16) : Color.white.opacity(0.14), lineWidth: 0.8)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(appearance.glassOpen ? "关闭磁带仓门" : "打开磁带仓门")
            .accessibilityIdentifier("duoOpen.toggleGlass")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background {
            Capsule(style: .continuous)
                .fill(isLightBoard ? Color(white: 0.90).opacity(0.86) : Color(white: 0.08).opacity(0.86))
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    .white.opacity(isLightBoard ? 0.65 : 0.22),
                                    .black.opacity(isLightBoard ? 0.20 : 0.55)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1.0
                        )
                }
                .shadow(color: .black.opacity(0.42), radius: 14, y: 6)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("duoOpen.playControls")
    }

    private func transportKey(_ action: OneTapeTransportAction) -> some View {
        let label: String
        let identifier: String
        switch action {
        case .previous:
            label = "上一首"
            identifier = "tape.previous"
        case .play:
            label = playKeyEngaged ? "暂停" : "播放"
            identifier = "tape.play"
        case .next:
            label = "下一首"
            identifier = "tape.next"
        }

        return OneTapeTransportKey(
            supportsHold: action != .play,
            hitDiameter: 54,
            action: { onTransport(action) },
            onPressBegan: {
                if action == .play, !playKeyEngaged { onPlayPressBegan() }
            },
            onHoldBegan: {
                if readout.hasTrack {
                    windingDirection = action == .previous ? -1 : 1
                    onBeginWind(windingDirection)
                }
            },
            onHoldEnded: {
                windingDirection = 0
                onEndWind($0)
            },
            appearance: appearance,
            artworkColor: artworkColor,
            transportAction: action,
            isPlayKey: action == .play,
            illuminated: action == .play && playKeyEngaged,
            quarterTurns: 0
        )
        .frame(width: 54, height: 54)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(label)
    }
}
