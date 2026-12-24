import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// Lock Screen banner and Dynamic Island Live Activity displaying a miniature
/// dual-spool cassette deck with live interactive transport intents.
struct OneTapeLiveActivityWidget: Widget {
    private let accent = Color(red: 0.95, green: 0.47, blue: 0.18)
    private let ivory = Color(red: 0.94, green: 0.94, blue: 0.91)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: OneTapeLiveActivityAttributes.self) { context in
            lockScreenBanner(state: context.state)
                .activityBackgroundTint(Color(red: 0.06, green: 0.065, blue: 0.07))
                .activitySystemActionForegroundColor(ivory)
                .widgetURL(OneTapeWidgetConstants.deepLinkURL)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        MiniCassetteSpools(isPlaying: state.isPlaying, accent: accent, size: 22)
                        Text("SIDE \(state.sideLabel)")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(accent)
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(state.isPlaying ? accent : .white.opacity(0.32))
                            .frame(width: 6, height: 6)
                        Text(String(format: "%02d/%02d", state.trackNumber, state.trackCount))
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.62))
                    }
                    .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text(state.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(ivory)
                            .lineLimit(1)
                        Text(state.artist)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 10) {
                        tapeProgressRail(state: state)
                        HStack(spacing: 26) {
                            Button(intent: OneTapePreviousTrackIntent()) {
                                Image(systemName: "backward.fill")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(ivory.opacity(0.82))
                            }
                            .buttonStyle(.plain)

                            Button(intent: OneTapeTogglePlaybackIntent()) {
                                Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(state.isPlaying ? .black : ivory)
                                    .frame(width: 34, height: 34)
                                    .background(state.isPlaying ? accent : .white.opacity(0.16), in: Circle())
                            }
                            .buttonStyle(.plain)

                            Button(intent: OneTapeNextTrackIntent()) {
                                Image(systemName: "forward.fill")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(ivory.opacity(0.82))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 4)
                }
            } compactLeading: {
                MiniCassetteSpools(isPlaying: state.isPlaying, accent: accent, size: 17)
                    .padding(.leading, 2)
            } compactTrailing: {
                HStack(spacing: 4) {
                    Text(state.sideLabel)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(state.isPlaying ? accent : .white.opacity(0.6))
                    Image(systemName: state.isPlaying ? "waveform" : "pause.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(state.isPlaying ? accent : .white.opacity(0.55))
                }
                .padding(.trailing, 2)
            } minimal: {
                MiniCassetteSpools(isPlaying: state.isPlaying, accent: accent, size: 15)
            }
            .keylineTint(accent)
            .widgetURL(OneTapeWidgetConstants.deepLinkURL)
        }
    }

    private func lockScreenBanner(state: OneTapeLiveActivityAttributes.ContentState) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(white: 0.13))
                        .overlay {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(.white.opacity(0.12), lineWidth: 0.8)
                        }
                    VStack(spacing: 3) {
                        MiniCassetteSpools(isPlaying: state.isPlaying, accent: accent, size: 22)
                        Text("SIDE \(state.sideLabel)")
                            .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(accent)
                    }
                }
                .frame(width: 48, height: 48)

                VStack(alignment: .leading, spacing: 2.5) {
                    Text(state.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(ivory)
                        .lineLimit(1)
                    Text("\(state.artist) · \(state.album)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.54))
                        .lineLimit(1)
                }
                Spacer(minLength: 6)

                HStack(spacing: 10) {
                    Button(intent: OneTapePreviousTrackIntent()) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(ivory.opacity(0.75))
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)

                    Button(intent: OneTapeTogglePlaybackIntent()) {
                        Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(state.isPlaying ? .black : ivory)
                            .frame(width: 34, height: 34)
                            .background(state.isPlaying ? accent : .white.opacity(0.15), in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button(intent: OneTapeNextTrackIntent()) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(ivory.opacity(0.75))
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                }
            }
            tapeProgressRail(state: state)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private func tapeProgressRail(state: OneTapeLiveActivityAttributes.ContentState) -> some View {
        let fraction = state.durationSeconds > 0
            ? min(1, max(0, state.positionSeconds / state.durationSeconds))
            : min(1, max(0, state.progress))
        return HStack(spacing: 8) {
            Text(formatClock(state.positionSeconds))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.45))
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.14)).frame(height: 3)
                    Capsule().fill(accent).frame(width: geo.size.width * fraction, height: 3)
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 12)
            Text(formatClock(state.durationSeconds))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.45))
        }
    }

    private func formatClock(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

private struct MiniCassetteSpools: View {
    let isPlaying: Bool
    let accent: Color
    let size: CGFloat

    var body: some View {
        HStack(spacing: size * 0.20) {
            spool
            spool
        }
        .padding(.horizontal, size * 0.16)
        .padding(.vertical, size * 0.12)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: size * 0.22))
        .overlay {
            RoundedRectangle(cornerRadius: size * 0.22)
                .strokeBorder(isPlaying ? accent.opacity(0.75) : .white.opacity(0.24), lineWidth: 0.9)
        }
    }

    private var spool: some View {
        Circle()
            .strokeBorder(isPlaying ? accent : .white.opacity(0.72), lineWidth: max(1.1, size * 0.085))
            .frame(width: size * 0.42, height: size * 0.42)
            .overlay {
                Circle()
                    .fill(isPlaying ? accent : .white.opacity(0.55))
                    .frame(width: max(2, size * 0.14), height: max(2, size * 0.14))
            }
    }
}
