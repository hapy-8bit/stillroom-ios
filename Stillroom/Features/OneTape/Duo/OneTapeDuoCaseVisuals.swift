import SwiftUI
import UIKit

/// Tactile injection-molded Norelco upright cassette jewel case (Front):
/// - Thick translucent album-tinted polycarbonate outer casing with double-wall bevel
///   and bright refractive light-piping edges
/// - Dedicated left `20 pt` translucent hinge spine featuring molded vertical grip ribs,
///   recessed hinge pin barrels, and internal clamshell wall seam
/// - Recessed matte paper J-card sitting physically beneath the glossy acrylic lid with
///   molded clear J-card retainer tabs and a dynamic specular studio glare sweeping live
///   as the box rotates 90° clockwise or flips in the user's hand.
struct OneTapeDuoCaseFrontView: View {
    let collection: MusicCollection
    let trackCount: Int
    let artwork: UIImage?
    let palette: OneTapeCasePalette
    let isCurrentCollection: Bool
    let isPlaying: Bool
    let formatBadge: String
    let caseSize: CGSize
    var specularShift: CGFloat = 0

    private let accent = Color(red: 0.96, green: 0.36, blue: 0.16)

    var body: some View {
        let w = caseSize.width
        let h = caseSize.height
        let spineBandW: CGFloat = 20
        let outerWall: CGFloat = 6.5
        let insertW = w - spineBandW - outerWall - 2

        ZStack(alignment: .topLeading) {
            // 1. Thick translucent album-colored polycarbonate outer tray body
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [palette.caseSide.opacity(0.95), palette.caseShellTint, palette.caseSideDeep],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // 2. Left translucent molded hinge spine with vertical grip grooves & refractive edge
            HStack(spacing: 0) {
                OneTapeDuoMoldedSpineStrip(palette: palette, width: spineBandW, isTrailing: false)
                Spacer(minLength: 0)
            }

            // 3. Recessed matte paper J-Card seated inside the clear front lid cavity
            VStack(spacing: 0) {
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
                .frame(width: insertW, height: insertW)
                .clipped()

                // Physical J-card fold crease
                Rectangle().fill(.black.opacity(0.34)).frame(height: 1.0)
                Rectangle().fill(.white.opacity(0.28)).frame(height: 0.8)

                // Matte paper lower J-card catalog panel
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center) {
                        Capsule()
                            .fill(isCurrentCollection ? accent : palette.accentStrip)
                            .frame(width: 22, height: 3.5)
                        Spacer(minLength: 4)
                        Text(isCurrentCollection ? (isPlaying ? "PLAYING" : "IN DECK") : "TYPE I · \(formatBadge)")
                            .font(.custom("GeistMono-Regular", size: 8.8))
                            .foregroundStyle(isCurrentCollection ? accent : palette.ink.opacity(0.60))
                    }

                    Text(collection.title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(palette.ink)
                        .lineLimit(2)

                    Text(collection.subtitle.isEmpty ? "未知艺人" : collection.subtitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(palette.ink.opacity(0.68))
                        .lineLimit(1)

                    Spacer(minLength: 2)

                    HStack {
                        Text("\(max(1, trackCount)) TRACKS · 滑动翻面")
                            .font(.custom("GeistMono-Regular", size: 8.2))
                        Spacer()
                        if let year = collection.year, (1920...2099).contains(year) {
                            Text(String(year))
                                .font(.custom("GeistMono-Regular", size: 8.2))
                        }
                    }
                    .foregroundStyle(palette.ink.opacity(0.56))
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(
                    LinearGradient(
                        colors: [palette.paper, palette.paperShadow],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }
            .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
            // Crisp recessed cavity shadow so paper clearly sits behind the clear acrylic lid
            .overlay {
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.black.opacity(0.52), .black.opacity(0.18), .white.opacity(0.24)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.2
                    )
            }
            .padding(.leading, spineBandW + 1)
            .padding(.trailing, outerWall)
            .padding(.vertical, outerWall)

            // 4. Glossy clear molded acrylic front lid optics, retainer tabs & live studio glare
            OneTapeDuoCaseAcrylicOverlay(
                palette: palette,
                width: w,
                height: h,
                hingeOnTrailing: false,
                specularShift: specularShift
            )
        }
        .frame(width: w, height: h)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .accessibilityLabel("\(collection.title) 磁带封面，轻点或左右滑动翻转查看 A/B 面曲目表")
    }
}

/// Tactile physical rear side of the molded Norelco cassette jewel case:
/// - Album-cover-tinted translucent polystyrene rear tray with molded twin circular
///   cassette reel-lock pins & reinforcing rib geometry subtly visible inside the acrylic
/// - Mirrored right-edge `20 pt` molded hinge spine with pin barrels & grip ribs
/// - Crisp Side A / Side B printed J-card tracklist visible behind glossy acrylic optics.
struct OneTapeDuoCaseBackView: View {
    let collection: MusicCollection
    let tracks: [Track]
    let artwork: UIImage?
    let palette: OneTapeCasePalette
    let currentTrackID: String?
    let isPlaying: Bool
    let formatBadge: String
    let caseSize: CGSize
    var specularShift: CGFloat = 0
    let onSelectTrack: (Int) -> Void

    private let accent = Color(red: 0.96, green: 0.36, blue: 0.16)

    var body: some View {
        let split = tracks.count >= 2 ? (tracks.count + 1) / 2 : tracks.count
        let sideA = Array(tracks.prefix(split))
        let sideB = Array(tracks.dropFirst(split))
        let spineBandW: CGFloat = 20
        let outerWall: CGFloat = 6.5
        let insertW = caseSize.width - spineBandW - outerWall - 1
        let insertH = caseSize.height - outerWall * 2

        ZStack(alignment: .topLeading) {
            // 1. Thick translucent album-tinted polycarbonate outer rear tray
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [palette.caseSide.opacity(0.92), palette.caseShellTint, palette.caseSideDeep],
                        startPoint: .topTrailing,
                        endPoint: .bottomLeading
                    )
                )

            // 2. Mirrored right-edge molded hinge spine matching front's left spine
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                OneTapeDuoMoldedSpineStrip(palette: palette, width: spineBandW, isTrailing: true)
            }

            // 3. Recessed rear smoked-acrylic tray with molded Norelco twin reel-lock hubs
            //    Explicitly framed to `insertW × insertH` (zero blur for locked 60 FPS flips)
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: palette.caseSide.opacity(0.46), location: 0.0),
                        .init(color: palette.caseShellTint.opacity(0.92), location: 0.28),
                        .init(color: Color(white: 0.075).opacity(0.94), location: 0.72),
                        .init(color: palette.caseSideDeep.opacity(0.95), location: 1.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                // Subtle injection-molded rear tray twin circular spindle-lock posts & ribs
                moldedRearTrayStructure(width: insertW)
                    .allowsHitTesting(false)

                VStack(alignment: .leading, spacing: 0) {
                    // Header
                    HStack(alignment: .top, spacing: 6) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("J-CARD · SIDE A / B")
                                .font(.custom("GeistMono-Regular", size: 8.2))
                                .tracking(1.0)
                                .foregroundStyle(palette.caseSideHighlight)
                            Text(collection.title)
                                .font(.system(size: 13.0, weight: .bold))
                                .foregroundStyle(.white.opacity(0.96))
                                .lineLimit(1)
                            Text(collection.subtitle.isEmpty ? "未知艺人" : collection.subtitle)
                                .font(.system(size: 10.2))
                                .foregroundStyle(.white.opacity(0.60))
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Text(formatBadge)
                            .font(.custom("GeistMono-Regular", size: 8.6))
                            .foregroundStyle(palette.caseSideHighlight)
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 2.5)
                            .background(palette.caseSide.opacity(0.38), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .strokeBorder(palette.caseSideHighlight.opacity(0.50), lineWidth: 0.65)
                            }
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 11)
                    .padding(.bottom, 8)

                    Rectangle().fill(palette.caseSideHighlight.opacity(0.28)).frame(height: 0.7)
                        .padding(.horizontal, 10)

                    // Scrollable Side A & Side B track rows
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 10) {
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
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                    }

                    Rectangle().fill(palette.caseSideHighlight.opacity(0.20)).frame(height: 0.6)
                        .padding(.horizontal, 10)

                    // Authentic J-Card micro barcode footer
                    HStack(alignment: .center) {
                        Text("STILLROOM · A/B")
                            .font(.custom("GeistMono-Regular", size: 7.5))
                            .tracking(0.9)
                            .foregroundStyle(.white.opacity(0.48))
                        Spacer()
                        HStack(spacing: 1.2) {
                            ForEach(Array([2.0, 1.0, 3.0, 1.0, 2.0, 1.0, 1.0, 3.0, 1.0, 2.0, 1.0, 2.0].enumerated()), id: \.offset) { _, w in
                                Rectangle()
                                    .fill(palette.caseSideHighlight.opacity(0.50))
                                    .frame(width: w, height: 9.5)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7.5)
                }
            }
            .frame(width: insertW, height: insertH)
            .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.black.opacity(0.54), .black.opacity(0.22), .white.opacity(0.26)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.15
                    )
            }
            .padding(.leading, outerWall)
            .padding(.vertical, outerWall)

            // 4. Glossy rear acrylic lid reflections & mirrored hinge lugs
            OneTapeDuoCaseAcrylicOverlay(
                palette: palette,
                width: caseSize.width,
                height: caseSize.height,
                hingeOnTrailing: true,
                specularShift: specularShift
            )
        }
        .frame(width: caseSize.width, height: caseSize.height)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .accessibilityIdentifier("duoInspector.jCardTracklist")
    }

    /// Subtle translucent Norelco rear tray molding: twin circular reel-stopper pins
    /// with refractive bevels & structural rib lines seen softly through smoked acrylic.
    private func moldedRearTrayStructure(width: CGFloat) -> some View {
        ZStack {
            // Subtle molded side guide rails inside the back polystyrene shell
            HStack {
                Rectangle().fill(.white.opacity(0.06)).frame(width: 1.0)
                Spacer()
                Rectangle().fill(.white.opacity(0.06)).frame(width: 1.0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 24)

            VStack(spacing: caseSize.height * 0.21) {
                reelLockHub
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [.clear, palette.caseSideHighlight.opacity(0.11), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: width * 0.72, height: 1.0)
                reelLockHub
            }
        }
        .opacity(0.75)
    }

    private var reelLockHub: some View {
        ZStack {
            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.20), palette.caseSideHighlight.opacity(0.12), .black.opacity(0.32)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2.4
                )
                .frame(width: 50, height: 50)
            Circle()
                .strokeBorder(.white.opacity(0.11), lineWidth: 1.0)
                .frame(width: 28, height: 28)
            Circle()
                .fill(.black.opacity(0.26))
                .frame(width: 14, height: 14)
        }
    }

    private func trackSideSection(title: String, tracks: [Track], indexOffset: Int) -> some View {
        let sideSeconds = tracks.reduce(0.0) { $0 + max(0, $1.duration) }
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.custom("GeistMono-Regular", size: 9.2))
                    .fontWeight(.bold)
                    .tracking(1.4)
                    .foregroundStyle(palette.caseSideHighlight)
                Rectangle()
                    .fill(palette.caseSideHighlight.opacity(0.24))
                    .frame(height: 0.6)
                Text("\(tracks.count)首 · \(MediaTime.label(sideSeconds))")
                    .font(.custom("GeistMono-Regular", size: 8.2))
                    .foregroundStyle(.white.opacity(0.42))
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
                            .font(.custom("GeistMono-Regular", size: 10.2))
                            .foregroundStyle(isCurrent ? accent : .white.opacity(0.40))
                            .frame(width: 19, alignment: .leading)

                        Text(track.title)
                            .font(.system(size: 12.2, weight: isCurrent ? .semibold : .regular))
                            .foregroundStyle(isCurrent ? .white : .white.opacity(0.86))
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        if isCurrent && isPlaying {
                            Image(systemName: "waveform")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(accent)
                        } else {
                            Text(MediaTime.label(track.duration))
                                .font(.custom("GeistMono-Regular", size: 9.8))
                                .foregroundStyle(.white.opacity(0.42))
                                .monospacedDigit()
                        }
                    }
                    .padding(.vertical, 4.5)
                    .padding(.horizontal, 6)
                    .background(
                        isCurrent ? accent.opacity(0.20) : Color.white.opacity(0.001),
                        in: RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Molded translucent vertical spine channel along the hinge side of a Norelco case,
/// displaying internal light-piping, fine anti-slip grip ridges, and clamshell wall seam.
private struct OneTapeDuoMoldedSpineStrip: View {
    let palette: OneTapeCasePalette
    let width: CGFloat
    let isTrailing: Bool

    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: palette.caseSideHighlight.opacity(0.62), location: 0.0),
                    .init(color: palette.caseSide.opacity(0.95), location: 0.20),
                    .init(color: palette.caseSideDeep, location: 0.72),
                    .init(color: palette.caseSide.opacity(0.85), location: 1.0)
                ],
                startPoint: isTrailing ? .trailing : .leading,
                endPoint: isTrailing ? .leading : .trailing
            )

            // Subtle injection-molded horizontal finger-grip micro ridges along spine center
            VStack(spacing: 4.5) {
                ForEach(0..<10, id: \.self) { _ in
                    Capsule()
                        .fill(.white.opacity(0.16))
                        .frame(width: width * 0.42, height: 1.0)
                }
            }

            // Crisp internal optical refraction groove separating lid from rear tray
            HStack(spacing: 0) {
                if isTrailing {
                    Rectangle().fill(.black.opacity(0.50)).frame(width: 1.1)
                    Rectangle().fill(.white.opacity(0.32)).frame(width: 0.8)
                    Spacer(minLength: 0)
                    Rectangle().fill(.white.opacity(0.45)).frame(width: 1.3)
                } else {
                    Rectangle().fill(.white.opacity(0.48)).frame(width: 1.3)
                    Spacer(minLength: 0)
                    Rectangle().fill(.white.opacity(0.32)).frame(width: 0.8)
                    Rectangle().fill(.black.opacity(0.50)).frame(width: 1.1)
                }
            }
        }
        .frame(width: width)
    }
}

/// Solid 3D colored acrylic side wall rendered dynamically as the cassette jewel case
/// swings through 90° during flip or clockwise rotation — showing the two-piece clamshell
/// seam (clear front lid + album-colored back tray), bright specular ridge & spine title.
struct OneTapeDuoCaseSpineEdgeView: View {
    let title: String
    let palette: OneTapeCasePalette
    let height: CGFloat
    let projectedThickness: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.75), location: 0.0),
                            .init(color: palette.caseSideHighlight.opacity(0.92), location: 0.14),
                            .init(color: palette.caseSide, location: 0.44),
                            .init(color: .black.opacity(0.48), location: 0.56), // Two-piece clamshell seam
                            .init(color: palette.caseSideDeep, location: 0.66),
                            .init(color: palette.caseSideHighlight.opacity(0.68), location: 1.0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

            if projectedThickness > 11 {
                Text(title.uppercased())
                    .font(.custom("GeistMono-Regular", size: 8.5))
                    .fontWeight(.bold)
                    .tracking(1.6)
                    .foregroundStyle(palette.ink.opacity(0.80))
                    .lineLimit(1)
                    .rotationEffect(.degrees(90))
                    .frame(width: height * 0.72)
                    .clipped()
            }

            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(.white.opacity(0.58), lineWidth: 1.0)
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
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [palette.caseSideDeep.opacity(0.96), palette.caseShellTint],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(palette.caseSideHighlight.opacity(0.62), lineWidth: 1.4)
                }

            VStack(spacing: caseSize.height * 0.22) {
                spindlePost
                spindlePost
            }
            .opacity(0.75)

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
                        .strokeBorder(palette.caseSideHighlight.opacity(0.62), lineWidth: 1.1)
                }
                .shadow(color: .black.opacity(0.55), radius: 14, x: 6, y: 6)
                .offset(
                    x: slidingOut ? slideOffset.width : 0,
                    y: slidingOut ? slideOffset.height : 0
                )
                .scaleEffect(slidingOut ? 0.94 : 1.0)
                .opacity(slidingOut ? 0.0 : 1.0)
        }
        .frame(width: caseSize.width, height: caseSize.height)
    }

    private var spindlePost: some View {
        ZStack {
            Circle()
                .strokeBorder(palette.caseSideHighlight.opacity(0.38), lineWidth: 2.2)
                .frame(width: 36, height: 36)
            Circle()
                .fill(Color.black.opacity(0.82))
                .frame(width: 14, height: 14)
        }
    }
}

/// High-clarity injection-molded acrylic casing optics:
/// - Sharp diagonal softbox studio reflection + grazing secondary glass sweep (shifting live)
/// - Double-wall refractive light-piping outer bezel + inner chamfer groove
/// - Top/bottom edge catch-lights, molded hinge pin barrels & clear J-card retainer clips.
struct OneTapeDuoCaseAcrylicOverlay: View {
    let palette: OneTapeCasePalette
    let width: CGFloat
    let height: CGFloat
    var hingeOnTrailing: Bool = false
    var specularShift: CGFloat = 0

    var body: some View {
        let s = min(0.28, max(-0.28, specularShift))
        ZStack {
            // 1. High-clarity hard-acrylic studio softbox reflection + sharp specular streak
            LinearGradient(
                stops: [
                    .init(color: .clear, location: max(0.0, 0.05 + s)),
                    .init(color: .white.opacity(0.08), location: max(0.02, 0.14 + s)),
                    .init(color: .white.opacity(0.30), location: max(0.05, 0.19 + s)),
                    .init(color: .white.opacity(0.10), location: max(0.09, 0.25 + s)),
                    .init(color: .clear, location: min(1.0, 0.34 + s)),
                    .init(color: .white.opacity(0.03), location: min(1.0, 0.65 + s)),
                    .init(color: .white.opacity(0.13), location: min(1.0, 0.77 + s)),
                    .init(color: .white.opacity(0.03), location: min(1.0, 0.85 + s)),
                    .init(color: .clear, location: min(1.0, 0.91 + s))
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // 2. Thick light-piped clear polycarbonate outer bezel
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.82), location: 0.0),
                            .init(color: palette.caseSideHighlight.opacity(0.80), location: 0.32),
                            .init(color: palette.caseSide.opacity(0.45), location: 0.66),
                            .init(color: .white.opacity(0.56), location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2.0
                )

            // 3. Recessed inner plastic wall bevel line (creates tangible 4pt wall thickness)
            RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                .inset(by: 4.5)
                .strokeBorder(
                    LinearGradient(
                        colors: [.black.opacity(0.42), .white.opacity(0.28), .black.opacity(0.26)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.1
                )

            // 4. Razor-sharp top & bottom edge glass catch-lights
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.clear, .white.opacity(0.68), .white.opacity(0.28), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 1.4)
                .padding(.horizontal, 14)
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.top, 2.2)

            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.clear, palette.caseSideHighlight.opacity(0.42), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 1.1)
                .padding(.horizontal, 18)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 2.2)

            // 5. Recessed clear hinge pin barrels (left on front, mirrored right on back)
            VStack {
                hingeBarrel
                Spacer()
                hingeBarrel
            }
            .padding(.vertical, 34)
            .padding(hingeOnTrailing ? .trailing : .leading, 4.0)
            .frame(maxWidth: .infinity, alignment: hingeOnTrailing ? .trailing : .leading)

            // 6. Molded clear J-card retainer clips & opening thumb notch on the opposite edge
            VStack {
                retainerClip
                Spacer()
                RoundedRectangle(cornerRadius: 1.4)
                    .fill(.white.opacity(0.36))
                    .frame(width: 2.6, height: 34)
                    .overlay {
                        RoundedRectangle(cornerRadius: 1.4).stroke(.black.opacity(0.35), lineWidth: 0.5)
                    }
                Spacer()
                retainerClip
            }
            .padding(.vertical, 44)
            .padding(hingeOnTrailing ? .leading : .trailing, 4.2)
            .frame(maxWidth: .infinity, alignment: hingeOnTrailing ? .leading : .trailing)
        }
        .frame(width: width, height: height)
        .allowsHitTesting(false)
    }

    private var hingeBarrel: some View {
        RoundedRectangle(cornerRadius: 1.8)
            .fill(
                LinearGradient(
                    colors: [.white.opacity(0.72), palette.caseSideHighlight.opacity(0.48), .black.opacity(0.30)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: 4.5, height: 28)
            .overlay {
                RoundedRectangle(cornerRadius: 1.8).stroke(.black.opacity(0.42), lineWidth: 0.6)
            }
    }

    private var retainerClip: some View {
        RoundedRectangle(cornerRadius: 1.2)
            .fill(.white.opacity(0.30))
            .frame(width: 6.5, height: 10)
            .overlay {
                RoundedRectangle(cornerRadius: 1.2).stroke(.black.opacity(0.32), lineWidth: 0.55)
            }
    }
}
