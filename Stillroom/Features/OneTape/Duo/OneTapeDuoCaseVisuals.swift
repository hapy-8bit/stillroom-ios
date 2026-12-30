import SwiftUI
import UIKit

/// Upright Norelco front jewel case rendered with album-cover-tinted acrylic side walls,
/// molded hinge lugs, square cover art, J-card fold crease, and specular plastic optics.
struct OneTapeDuoCaseFrontView: View {
    let collection: MusicCollection
    let trackCount: Int
    let artwork: UIImage?
    let palette: OneTapeCasePalette
    let isCurrentCollection: Bool
    let isPlaying: Bool
    let formatBadge: String
    let caseSize: CGSize

    private let accent = Color(red: 0.96, green: 0.36, blue: 0.16)

    var body: some View {
        let w = caseSize.width
        let h = caseSize.height
        let spineBandW: CGFloat = 15
        let artSize = w - spineBandW - 8

        ZStack(alignment: .topLeading) {
            // Album-cover-tinted polystyrene outer casing
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(palette.caseShellTint)

            // Visible colored left spine edge along the hinge side matching album cover hue
            HStack(spacing: 0) {
                LinearGradient(
                    colors: [palette.caseSide, palette.caseSideDeep],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(width: spineBandW)
                .overlay(alignment: .trailing) {
                    Rectangle().fill(.black.opacity(0.45)).frame(width: 1)
                }
                .overlay(alignment: .leading) {
                    Rectangle().fill(palette.caseSideHighlight.opacity(0.48)).frame(width: 1.2)
                }
                Spacer(minLength: 0)
            }

            VStack(spacing: 0) {
                // Full 1:1 album cover art on top of vertical J-card
                ZStack {
                    if let artwork {
                        Image(uiImage: artwork)
                            .resizable()
                            .scaledToFill()
                    } else {
                        palette.paper
                        Image(systemName: "recordingtape")
                            .font(.system(size: 42, weight: .light))
                            .foregroundStyle(palette.ink.opacity(0.32))
                    }
                }
                .frame(width: artSize, height: artSize)
                .clipped()

                // Horizontal J-card physical fold score
                Rectangle().fill(.black.opacity(0.28)).frame(height: 1)
                Rectangle().fill(.white.opacity(0.20)).frame(height: 0.8)

                // Color-matched lower J-card title & catalog block
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center) {
                        Capsule()
                            .fill(isCurrentCollection ? accent : palette.accentStrip)
                            .frame(width: 24, height: 3.5)
                        Spacer(minLength: 4)
                        Text(isCurrentCollection ? (isPlaying ? "PLAYING" : "IN DECK") : "TYPE I · \(formatBadge)")
                            .font(.custom("GeistMono-Regular", size: 9))
                            .foregroundStyle(isCurrentCollection ? accent : palette.ink.opacity(0.58))
                    }

                    Text(collection.title)
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(palette.ink)
                        .lineLimit(2)

                    Text(collection.subtitle.isEmpty ? "未知艺人" : collection.subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.ink.opacity(0.68))
                        .lineLimit(1)

                    Spacer(minLength: 2)

                    HStack {
                        Text("\(max(1, trackCount)) TRACKS · 轻点/滑动翻面")
                            .font(.custom("GeistMono-Regular", size: 8.5))
                        Spacer()
                        if let year = collection.year, (1920...2099).contains(year) {
                            Text(String(year))
                                .font(.custom("GeistMono-Regular", size: 8.5))
                        }
                    }
                    .foregroundStyle(palette.ink.opacity(0.54))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(
                    LinearGradient(
                        colors: [palette.paper, palette.paperShadow],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .padding(.leading, spineBandW + 1)
            .padding(.trailing, 7)
            .padding(.vertical, 7)

            OneTapeDuoCaseAcrylicOverlay(palette: palette, width: w, height: h)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityLabel("\(collection.title) 磁带封面，轻点或左右滑动翻转查看 A/B 面曲目表")
    }
}

/// Flipped rear side of the cassette jewel case displaying Side A & Side B tracklists,
/// side durations, cover-tinted acrylic outer wall, and direct tap-to-load playback.
struct OneTapeDuoCaseBackView: View {
    let collection: MusicCollection
    let tracks: [Track]
    let artwork: UIImage?
    let palette: OneTapeCasePalette
    let currentTrackID: String?
    let isPlaying: Bool
    let formatBadge: String
    let caseSize: CGSize
    let onSelectTrack: (Int) -> Void

    private let accent = Color(red: 0.96, green: 0.36, blue: 0.16)

    var body: some View {
        let split = tracks.count >= 2 ? (tracks.count + 1) / 2 : tracks.count
        let sideA = Array(tracks.prefix(split))
        let sideB = Array(tracks.dropFirst(split))

        ZStack {
            // Cover-tinted rear polystyrene frame
            palette.caseShellTint

            if let artwork {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
                    .frame(width: caseSize.width, height: caseSize.height)
                    .blur(radius: 28)
                    .opacity(0.32)
                    .clipped()
            }
            Color(white: 0.05).opacity(0.78)

            // Right-edge album-colored spine trim (mirror of front's left spine when flipped 180°)
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                LinearGradient(
                    colors: [palette.caseSide, palette.caseSideDeep],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(width: 8)
                .overlay(alignment: .leading) {
                    Rectangle().fill(.black.opacity(0.45)).frame(width: 0.8)
                }
            }

            VStack(alignment: .leading, spacing: 0) {
                // Header
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("J-CARD · SIDE A / B")
                            .font(.custom("GeistMono-Regular", size: 8.5))
                            .tracking(1.1)
                            .foregroundStyle(palette.caseSideHighlight)
                        Text(collection.title)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.95))
                            .lineLimit(1)
                        Text(collection.subtitle.isEmpty ? "未知艺人" : collection.subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.56))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Text(formatBadge)
                        .font(.custom("GeistMono-Regular", size: 9.5))
                        .foregroundStyle(palette.caseSideHighlight)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(palette.caseSide.opacity(0.35), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .strokeBorder(palette.caseSideHighlight.opacity(0.35), lineWidth: 0.6)
                        }
                }
                .padding(.leading, 14)
                .padding(.trailing, 18)
                .padding(.top, 14)
                .padding(.bottom, 10)

                Rectangle().fill(palette.caseSideHighlight.opacity(0.22)).frame(height: 0.7)
                    .padding(.leading, 14)
                    .padding(.trailing, 18)

                // Scrollable Side A & Side B track rows
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        if !sideA.isEmpty {
                            trackSideSection(title: "SIDE A", tracks: sideA, indexOffset: 0)
                        }
                        if !sideB.isEmpty {
                            trackSideSection(title: "SIDE B", tracks: sideB, indexOffset: split)
                        }
                        if tracks.isEmpty {
                            Text("暂无曲目信息")
                                .font(.system(size: 12))
                                .foregroundStyle(.white.opacity(0.45))
                                .padding(.vertical, 20)
                        }
                    }
                    .padding(.leading, 14)
                    .padding(.trailing, 18)
                    .padding(.vertical, 10)
                }

                Rectangle().fill(palette.caseSideHighlight.opacity(0.18)).frame(height: 0.6)
                    .padding(.leading, 14)
                    .padding(.trailing, 18)

                // Authentic J-Card micro barcode footer
                HStack(alignment: .center) {
                    Text("STILLROOM · A/B")
                        .font(.custom("GeistMono-Regular", size: 8))
                        .tracking(1.0)
                        .foregroundStyle(.white.opacity(0.42))
                    Spacer()
                    HStack(spacing: 1.4) {
                        ForEach(Array([2.0, 1.0, 3.0, 1.0, 2.0, 1.0, 1.0, 3.0, 1.0, 2.0, 1.0, 2.0].enumerated()), id: \.offset) { _, w in
                            Rectangle()
                                .fill(palette.caseSideHighlight.opacity(0.42))
                                .frame(width: w, height: 11)
                        }
                    }
                }
                .padding(.leading, 14)
                .padding(.trailing, 18)
                .padding(.vertical, 9)
            }

            OneTapeDuoCaseAcrylicOverlay(palette: palette, width: caseSize.width, height: caseSize.height, hingeOnTrailing: true)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityIdentifier("duoInspector.jCardTracklist")
    }

    private func trackSideSection(title: String, tracks: [Track], indexOffset: Int) -> some View {
        let sideSeconds = tracks.reduce(0.0) { $0 + max(0, $1.duration) }
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.custom("GeistMono-Regular", size: 9.5))
                    .fontWeight(.bold)
                    .tracking(1.4)
                    .foregroundStyle(palette.caseSideHighlight)
                Rectangle()
                    .fill(palette.caseSideHighlight.opacity(0.24))
                    .frame(height: 0.6)
                Text("\(tracks.count)首 · \(MediaTime.label(sideSeconds))")
                    .font(.custom("GeistMono-Regular", size: 8.5))
                    .foregroundStyle(.white.opacity(0.40))
                    .monospacedDigit()
            }
            .padding(.bottom, 3)

            ForEach(Array(tracks.enumerated()), id: \.element.id) { localIdx, track in
                let globalIndex = indexOffset + localIdx
                let isCurrent = track.id == currentTrackID
                Button {
                    onSelectTrack(globalIndex)
                } label: {
                    HStack(spacing: 8) {
                        Text(String(format: "%02d", globalIndex + 1))
                            .font(.custom("GeistMono-Regular", size: 10.5))
                            .foregroundStyle(isCurrent ? accent : .white.opacity(0.38))
                            .frame(width: 20, alignment: .leading)

                        Text(track.title)
                            .font(.system(size: 12.5, weight: isCurrent ? .semibold : .regular))
                            .foregroundStyle(isCurrent ? .white : .white.opacity(0.84))
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        if isCurrent && isPlaying {
                            Image(systemName: "waveform")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(accent)
                        } else {
                            Text(MediaTime.label(track.duration))
                                .font(.custom("GeistMono-Regular", size: 10))
                                .foregroundStyle(.white.opacity(0.40))
                                .monospacedDigit()
                        }
                    }
                    .padding(.vertical, 5)
                    .padding(.horizontal, 6)
                    .background(
                        isCurrent ? accent.opacity(0.18) : Color.white.opacity(0.001),
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Visible 3D colored acrylic side wall rendered dynamically as the cassette jewel case
/// swings through 90° during flip or clockwise lift rotation, giving authentic Norelco box depth.
struct OneTapeDuoCaseSpineEdgeView: View {
    let title: String
    let palette: OneTapeCasePalette
    let height: CGFloat
    /// Effective projected width (`0..24 pt`) proportional to `|sin(flipAngle)|`.
    let projectedThickness: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [palette.caseSideHighlight.opacity(0.82), palette.caseSide, palette.caseSideDeep],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

            if projectedThickness > 10 {
                Text(title.uppercased())
                    .font(.custom("GeistMono-Regular", size: 8.5))
                    .fontWeight(.bold)
                    .tracking(1.6)
                    .foregroundStyle(palette.ink.opacity(0.75))
                    .lineLimit(1)
                    .rotationEffect(.degrees(90))
                    .frame(width: height * 0.72)
                    .clipped()
            }

            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(palette.caseSideHighlight.opacity(0.68), lineWidth: 1.0)
        }
        .frame(width: max(1, projectedThickness), height: height - 4)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Inner smoked album-tinted tray revealed when the clamshell front cover swings open.
struct OneTapeDuoCaseClamshellTray: View {
    let palette: OneTapeCasePalette
    let caseSize: CGSize
    let slidingOut: Bool
    let slideOffset: CGSize

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(palette.caseShellTint.opacity(0.96))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(palette.caseSideHighlight.opacity(0.45), lineWidth: 1.2)
                }

            VStack(spacing: caseSize.height * 0.22) {
                spindlePost
                spindlePost
            }
            .opacity(0.68)

            // Miniature cassette lifting out of the tray and gliding across the fold into the deck
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [palette.paper, palette.paperShadow],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: caseSize.width * 0.78, height: caseSize.height * 0.80)
                .overlay {
                    VStack(spacing: 28) {
                        Circle().strokeBorder(palette.ink.opacity(0.5), lineWidth: 3).frame(width: 28, height: 28)
                        Circle().strokeBorder(palette.ink.opacity(0.5), lineWidth: 3).frame(width: 28, height: 28)
                    }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(palette.caseSideHighlight.opacity(0.55), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.55), radius: 14, x: 6, y: 6)
                .offset(
                    x: slidingOut ? slideOffset.width : 0,
                    y: slidingOut ? slideOffset.height : 0
                )
                .scaleEffect(slidingOut ? 0.94 : 1.0)
                .opacity(slidingOut ? 0.0 : 1.0)
        }
    }

    private var spindlePost: some View {
        ZStack {
            Circle()
                .strokeBorder(palette.caseSideHighlight.opacity(0.30), lineWidth: 2)
                .frame(width: 34, height: 34)
            Circle()
                .fill(Color.black.opacity(0.8))
                .frame(width: 14, height: 14)
        }
    }
}

/// Shared acrylic casing reflection, cover-tinted refracted outer rim, and hinge lugs.
struct OneTapeDuoCaseAcrylicOverlay: View {
    let palette: OneTapeCasePalette
    let width: CGFloat
    let height: CGFloat
    var hingeOnTrailing: Bool = false

    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.14),
                    .init(color: .white.opacity(0.11), location: 0.28),
                    .init(color: .white.opacity(0.03), location: 0.40),
                    .init(color: .clear, location: 0.52),
                    .init(color: .white.opacity(0.05), location: 0.84),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            palette.caseSideHighlight.opacity(0.75),
                            palette.caseSide.opacity(0.35),
                            palette.caseSideHighlight.opacity(0.48)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.4
                )

            VStack {
                RoundedRectangle(cornerRadius: 1.5).fill(palette.caseSideHighlight.opacity(0.55)).frame(width: 3.5, height: 26)
                Spacer()
                RoundedRectangle(cornerRadius: 1.5).fill(palette.caseSideHighlight.opacity(0.55)).frame(width: 3.5, height: 26)
            }
            .padding(.vertical, 36)
            .padding(hingeOnTrailing ? .trailing : .leading, 3.5)
            .frame(maxWidth: .infinity, alignment: hingeOnTrailing ? .trailing : .leading)
        }
        .frame(width: width, height: height)
        .allowsHitTesting(false)
    }
}
