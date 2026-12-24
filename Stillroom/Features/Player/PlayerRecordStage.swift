import SwiftUI

/// The same record stays mounted through extraction and playback. A single interpolated
/// progress avoids a hero match across TabView's separate native hosting views.
struct PlayerRecordStage: View, Animatable {
    let track: Track
    let artwork: UIImage?
    let playing: Bool
    let position: Double
    let duration: Double
    let reducedMotion: Bool
    let onSeek: (Double) -> Void
    let origin: SleeveFlightOrigin?
    var progress: Double
    var swapProgress: Double
    let outgoing: Track?
    let outgoingArtwork: UIImage?
    let outgoingFraction: Double
    let swapDirection: Int
    let ready: Bool
    let onToggle: () -> Void
    let onAlbums: () -> Void
    let onFavorite: () -> Void
    let onClose: () -> Void
    let onSkip: (Int) -> Void
    let onShuffle: () -> Void
    let onRepeat: () -> Void
    let shuffled: Bool
    let repeatTitle: String
    let favorite: Bool

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(progress, swapProgress) }
        set { progress = newValue.first; swapProgress = newValue.second }
    }

    private var tracks: [Track] { outgoing.map { [$0, track] } ?? [track] }

    var body: some View {
        GeometryReader { geometry in
            let layout = PlayerStageGeometry(size: geometry.size)
            let pose = TurntableJourneyPose(progress: progress, origin: origin,
                                            container: geometry.frame(in: .global), reducedMotion: reducedMotion)
            let swap = TrackChangeMotion(progress: swapProgress, direction: swapDirection, reducedMotion: reducedMotion)
            ZStack(alignment: .topLeading) {
                backdropLayer(pose: pose, swap: swap)
                recordButton(pose: pose, swap: swap)
                if origin != nil && !reducedMotion {
                    sleeveLayer(pose: pose)
                }
                tonearmLayer(layout: layout, pose: pose, swap: swap)
                transportLayer(geometry: geometry, pose: pose, swap: swap)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()
        }
        .allowsHitTesting(ready)
        .accessibilityHidden(!ready)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("player.stage")
    }

    private func backdropLayer(pose: TurntableJourneyPose, swap: TrackChangeMotion) -> some View {
        ZStack {
            ForEach(tracks) { item in
                let isCurrent = item.id == track.id
                let itemOpacity = outgoing == nil ? 1.0 : (isCurrent ? swap.atmosphere : 1.0 - swap.atmosphere)
                TurntableBackdrop(track: item, artwork: isCurrent ? artwork : outgoingArtwork)
                    .equatable()
                    .opacity(itemOpacity)
            }
        }
        .opacity(pose.backdrop)
    }

    private func recordButton(pose: TurntableJourneyPose, swap: TrackChangeMotion) -> some View {
        let statePrefix = playing ? "暂停，" : "播放，"
        let a11yLabel: String = statePrefix + track.title
        let stateWord = playing ? "播放中" : "已暂停"
        let a11yValue: String = "\(stateWord)，\(MediaTime.label(position)) / \(MediaTime.label(duration))"
        return Button(action: onToggle) {
            ZStack {
                ForEach(tracks) { item in
                    recordDisc(for: item, pose: pose, swap: swap)
                }
            }
            .frame(width: pose.record.width, height: pose.record.height)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(a11yLabel)
        .accessibilityValue(a11yValue)
        .accessibilityHint("左右轻扫切歌，下滑返回；长按可选择专辑或收藏")
        // A visible moving record is not an operable playback button until it is placed.
        .accessibilityIdentifier(ready ? "player.record" : "player.record-in-flight")
        .accessibilityAction(named: "返回封套") { onClose() }
        .accessibilityAction(named: "下一首") { onSkip(1) }
        .accessibilityAction(named: "上一首") { onSkip(-1) }
        .contextMenu {
            recordContextMenu
        } preview: {
            // UIKit previews share neither the live clock nor its animated geometry.
            VinylRecord(track: track, artwork: artwork, reducedMotion: true, studio: true)
                .frame(width: 240, height: 240)
                .padding(12)
        }
        .position(x: pose.record.midX, y: pose.record.midY)
        .opacity(pose.recordOpacity)
    }

    @ViewBuilder
    private var recordContextMenu: some View {
        Button("选择专辑", systemImage: "square.stack", action: onAlbums)
            .accessibilityIdentifier("player.shelf")
        Button(favorite ? "取消喜欢" : "加入喜欢", systemImage: favorite ? "heart.fill" : "heart", action: onFavorite)
            .accessibilityIdentifier("player.favorite")
        Button("下一首", systemImage: "forward.end", action: { onSkip(1) })
        Button(shuffled ? "关闭随机播放" : "开启随机播放", systemImage: "shuffle", action: onShuffle)
        Button(repeatTitle, systemImage: "repeat", action: onRepeat)
        Button("返回封套", systemImage: "chevron.down", action: onClose)
            .accessibilityIdentifier("player.close")
    }

    private func sleeveLayer(pose: TurntableJourneyPose) -> some View {
        ArtworkView(track: track, image: artwork, printed: true)
            .frame(width: pose.sleeve.width, height: pose.sleeve.height)
            .overlay(Rectangle().strokeBorder(.white.opacity(0.16), lineWidth: 1))
            .shadow(color: .black.opacity(0.45), radius: 14, x: 5, y: 16)
            .rotationEffect(.degrees(pose.sleeveAngle))
            .position(x: pose.sleeve.midX, y: pose.sleeve.midY)
            .opacity(pose.sleeveOpacity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func tonearmLayer(layout: PlayerStageGeometry, pose: TurntableJourneyPose, swap: TrackChangeMotion) -> some View {
        let armPosition = outgoing != nil && swapProgress < 0.16 ? outgoingFraction * duration : position
        let armLanding = pose.needle * (outgoing == nil ? 1.0 : swap.needle)
        return TonearmView(playing: playing, position: armPosition, duration: duration,
                           reducedMotion: reducedMotion, landing: armLanding, onSeek: onSeek)
            .id(track.id)
            .frame(width: layout.tonearm.width, height: layout.tonearm.height)
            .position(x: layout.tonearm.midX, y: layout.tonearm.midY)
            .opacity(pose.armOpacity)
            .accessibilityIdentifier("player.tonearm")
    }

    private func transportLayer(geometry: GeometryProxy, pose: TurntableJourneyPose, swap: TrackChangeMotion) -> some View {
        VStack {
            Spacer(minLength: 0)
            TurntableTransport(track: track, playing: playing, outgoing: outgoing,
                               titleProgress: outgoing == nil ? 1.0 : swap.atmosphere,
                               onToggle: onToggle, onSkip: onSkip)
                .padding(.bottom, max(32, geometry.safeAreaInsets.bottom + 12))
        }
        .opacity(pose.controls)
        .offset(y: (1.0 - pose.controls) * 12)
    }

    private func recordDisc(for item: Track, pose: TurntableJourneyPose, swap: TrackChangeMotion) -> some View {
        let incoming = item.id == track.id
        let itemArt = incoming ? artwork : outgoingArtwork
        let isRunning = incoming && playing && pose.placed && (outgoing == nil || swap.needle > 0.95)
        let recordScale: Double = outgoing == nil ? 1.0 : (incoming ? swap.incomingScale : swap.outgoingScale)
        let recordOffsetFactor: Double = outgoing == nil ? 0.0 : (incoming ? swap.incomingX : swap.outgoingX)
        let recordOpacity: Double = outgoing == nil ? 1.0 : (incoming ? swap.incomingOpacity : swap.outgoingOpacity)
        return VinylRecord(track: item, artwork: itemArt, running: isRunning,
                           reducedMotion: reducedMotion, studio: true)
            .frame(width: pose.record.width, height: pose.record.height)
            .scaleEffect(recordScale)
            .offset(x: pose.record.width * recordOffsetFactor)
            .opacity(recordOpacity)
    }
}
