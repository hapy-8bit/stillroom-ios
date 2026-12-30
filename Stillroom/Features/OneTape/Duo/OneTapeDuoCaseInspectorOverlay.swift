import SwiftUI
import UIKit

/// Interactive 3D cassette jewel-case inspector hovering over the left companion pane,
/// reproducing the `tape · tape` Surface Duo choreography:
/// 1. 3D pop-out from tapped spine slot (`originRect`) into an upright glossy Norelco case
/// 2. Tap case or list button -> 3D Y-flip to dark translucent Side A / Side B J-Card tracklist
/// 3. Tap Play/Load or any track -> 3D clamshell front cover swings open `-105°` around its
///    leading hinge revealing the inner translucent tray while the tape glides rightward into
///    the adjacent right-half deck
/// 4. Tap scrim or close -> 3D perspective fold-back cleanly into `originRect`.
struct OneTapeDuoCaseInspectorOverlay: View {
    enum SlideDirection: Sendable {
        case towardLeading
        case towardTrailing
        case towardTop
        case towardBottom
    }

    let collection: MusicCollection
    let tracks: [Track]
    let artwork: UIImage?
    let currentTrackID: String?
    let isCurrentCollection: Bool
    let isPlaying: Bool
    let originRect: CGRect
    var originPitch: CGFloat = 0
    let containerSize: CGSize
    var slideDirection: SlideDirection = .towardLeading
    var initiallyPresented: Bool = false
    var initiallyShowingTracklist: Bool = false
    let onBeginDeckSwap: (MusicCollection, Int?) -> Void
    let onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: Phase
    @State private var showingTracklist: Bool
    @State private var clamshellOpen = false
    @State private var innerTapeSlidingOut = false
    @State private var choreographyTask: Task<Void, Never>?

    init(
        collection: MusicCollection,
        tracks: [Track],
        artwork: UIImage?,
        currentTrackID: String?,
        isCurrentCollection: Bool,
        isPlaying: Bool,
        originRect: CGRect,
        originPitch: CGFloat = 0,
        containerSize: CGSize,
        slideDirection: SlideDirection = .towardLeading,
        initiallyPresented: Bool = false,
        initiallyShowingTracklist: Bool = false,
        onBeginDeckSwap: @escaping (MusicCollection, Int?) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.collection = collection
        self.tracks = tracks
        self.artwork = artwork
        self.currentTrackID = currentTrackID
        self.isCurrentCollection = isCurrentCollection
        self.isPlaying = isPlaying
        self.originRect = originRect
        self.originPitch = originPitch
        self.containerSize = containerSize
        self.slideDirection = slideDirection
        self.initiallyPresented = initiallyPresented
        self.initiallyShowingTracklist = initiallyShowingTracklist
        self.onBeginDeckSwap = onBeginDeckSwap
        self.onDismiss = onDismiss
        _phase = State(initialValue: initiallyPresented ? .presenting : .entering)
        _showingTracklist = State(initialValue: initiallyShowingTracklist)
    }

    private enum Phase: Equatable {
        case entering
        case presenting
        case clamshellLoading
        case collapsing
    }

    private let accent = Color(red: 0.96, green: 0.36, blue: 0.16)

    private var palette: OneTapeCasePalette {
        OneTapeCasePalette(artwork: artwork)
    }

    private var caseSize: CGSize {
        // Classic upright Norelco jewel-case aspect (~0.64:1), safely scaled for both
        // wide left half (475×669) and upright bottom half (669×475).
        let maxH = max(210, min(378, containerSize.height - 126))
        let maxW = max(150, min(244, containerSize.width - 76))
        let ratio: CGFloat = 0.645
        let w = min(maxW, maxH * ratio)
        return CGSize(width: w, height: w / ratio)
    }

    private var targetCenter: CGPoint {
        CGPoint(x: containerSize.width * 0.5, y: containerSize.height * 0.455)
    }

    private var restingOriginCenter: CGPoint {
        originRect.width > 10 ? CGPoint(x: originRect.midX, y: originRect.midY) : targetCenter
    }

    private var isCollapsedPose: Bool {
        phase == .entering || phase == .collapsing
    }

    private var formatBadge: String {
        let mins = collection.duration / 60.0
        if mins <= 0 { return "C60" }
        if mins <= 46 { return "C46" }
        if mins <= 62 { return "C60" }
        if mins <= 92 { return "C90" }
        return "C120"
    }

    var body: some View {
        ZStack {
            // Dimmed studio scrim — tap outside to 3D fold back into the spine rack
            Color.black.opacity(isCollapsedPose ? 0.0 : 0.72)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    guard phase == .presenting else { return }
                    dismissWithFoldBack()
                }
                .accessibilityLabel("放回磁带盒")
                .accessibilityIdentifier("duoInspector.scrim")

            // 3D Upright Jewel Case / Clamshell / J-Card Tracklist
            ZStack {
                if phase == .clamshellLoading {
                    clamshellInnerTray
                }

                // Front cover or flipped J-Card back
                ZStack {
                    uprightFrontCase
                        .opacity(showingTracklist ? 0 : 1)
                        .rotation3DEffect(.degrees(showingTracklist ? -180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.48)

                    jCardTracklistPanel
                        .opacity(showingTracklist ? 1 : 0)
                        .rotation3DEffect(.degrees(showingTracklist ? 0 : 180), axis: (x: 0, y: 1, z: 0), perspective: 0.48)
                }
                .rotation3DEffect(
                    .degrees(clamshellOpen ? -104 : 0),
                    axis: (x: 0, y: 1, z: 0),
                    anchor: .leading,
                    perspective: 0.52
                )
            }
            .frame(width: caseSize.width, height: caseSize.height)
            .scaleEffect(isCollapsedPose ? 0.54 : 1.0)
            .rotation3DEffect(
                .degrees(isCollapsedPose ? OneTapeCaseGeometry.shelfAngle(pitch: originPitch) : 0),
                axis: (x: 1, y: 0, z: 0),
                perspective: 0.55
            )
            .rotationEffect(.degrees(isCollapsedPose ? -3.5 : 0))
            .opacity(isCollapsedPose ? 0.05 : 1.0)
            .position(isCollapsedPose ? restingOriginCenter : targetCenter)
            .shadow(color: .black.opacity(isCollapsedPose ? 0.15 : 0.74), radius: 28, y: 16)
            .onTapGesture {
                guard phase == .presenting else { return }
                toggleTracklist()
            }

            // Bottom circular hardware action cluster (Load / Tracklist / Close)
            actionBar
                .position(
                    x: containerSize.width * 0.5,
                    y: min(containerSize.height - 42, targetCenter.y + caseSize.height * 0.5 + 42)
                )
                .opacity(phase == .presenting ? 1 : 0)
                .scaleEffect(phase == .presenting ? 1 : 0.88)
        }
        .frame(width: containerSize.width, height: containerSize.height)
        .onAppear {
            if reduceMotion {
                phase = .presenting
            } else {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.80)) {
                    phase = .presenting
                }
            }
        }
        .onDisappear {
            choreographyTask?.cancel()
            choreographyTask = nil
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("duoInspector.overlay")
    }

    // MARK: - Upright Glossy Norelco Front Case

    private var uprightFrontCase: some View {
        let w = caseSize.width
        let h = caseSize.height
        let artSize = w - 20

        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(white: 0.05))

            VStack(spacing: 0) {
                // Full square album cover inset at top of vertical J-card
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

                // Horizontal J-card fold crease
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
                            .foregroundStyle(isCurrentCollection ? accent : palette.ink.opacity(0.56))
                    }

                    Text(collection.title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(palette.ink)
                        .lineLimit(2)

                    Text(collection.subtitle.isEmpty ? "未知艺人" : collection.subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.ink.opacity(0.68))
                        .lineLimit(1)

                    Spacer(minLength: 2)

                    HStack {
                        Text("\(max(1, tracks.count)) TRACKS · 轻点看曲目")
                            .font(.custom("GeistMono-Regular", size: 8.5))
                        Spacer()
                        if let year = collection.year, (1920...2099).contains(year) {
                            Text(String(year))
                                .font(.custom("GeistMono-Regular", size: 8.5))
                        }
                    }
                    .foregroundStyle(palette.ink.opacity(0.52))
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
            .padding(.leading, 13)
            .padding(.trailing, 7)
            .padding(.vertical, 8)

            // Realistic transparent acrylic case molding, hinge lugs & specular glare
            acrylicCaseOverlay(width: w, height: h)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityLabel("\(collection.title) 磁带封面，轻点查看 A/B 面曲目表")
    }

    // MARK: - Flipped Dark Translucent J-Card Side A / Side B Tracklist

    private var jCardTracklistPanel: some View {
        let split = tracks.count >= 2 ? tracks.count / 2 : tracks.count
        let sideA = Array(tracks.prefix(split))
        let sideB = Array(tracks.dropFirst(split))

        return ZStack {
            // Subtle blurred album cover paper backing
            if let artwork {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
                    .frame(width: caseSize.width, height: caseSize.height)
                    .blur(radius: 26)
                    .opacity(0.28)
                    .clipped()
            }
            Color(white: 0.06).opacity(0.84)

            VStack(alignment: .leading, spacing: 0) {
                // Header
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("J-CARD · TYPE I NORMAL")
                            .font(.custom("GeistMono-Regular", size: 8.5))
                            .tracking(1.1)
                            .foregroundStyle(accent)
                        Text(collection.title)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.94))
                            .lineLimit(1)
                        Text(collection.subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.52))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Text(formatBadge)
                        .font(.custom("GeistMono-Regular", size: 9.5))
                        .foregroundStyle(.white.opacity(0.55))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 10)

                Rectangle().fill(.white.opacity(0.12)).frame(height: 0.6).padding(.horizontal, 14)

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
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }

                Rectangle().fill(.white.opacity(0.10)).frame(height: 0.6).padding(.horizontal, 14)

                // Authentic J-Card micro barcode footer
                HStack(alignment: .center) {
                    Text("STILLROOM ANALOG")
                        .font(.custom("GeistMono-Regular", size: 8))
                        .tracking(1.0)
                        .foregroundStyle(.white.opacity(0.36))
                    Spacer()
                    jCardBarcode
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.white.opacity(0.24), lineWidth: 1)
        }
        .accessibilityIdentifier("duoInspector.tracklist")
    }

    private func trackSideSection(title: String, tracks: [Track], indexOffset: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.custom("GeistMono-Regular", size: 9))
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.44))
                .padding(.bottom, 2)

            ForEach(Array(tracks.enumerated()), id: \.element.id) { localIdx, track in
                let globalIndex = indexOffset + localIdx
                let active = track.id == currentTrackID
                Button {
                    triggerClamshellLoad(trackIndex: globalIndex)
                } label: {
                    HStack(spacing: 8) {
                        Text(String(format: "%02d", globalIndex + 1))
                            .font(.custom("GeistMono-Regular", size: 10))
                            .foregroundStyle(active ? accent : .white.opacity(0.38))
                            .frame(width: 18, alignment: .leading)

                        Text(track.title)
                            .font(.system(size: 12.5, weight: active ? .semibold : .regular))
                            .foregroundStyle(active ? accent : .white.opacity(0.88))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Text(MediaTime.label(track.duration))
                            .font(.custom("GeistMono-Regular", size: 10))
                            .foregroundStyle(.white.opacity(0.44))
                    }
                    .padding(.vertical, 5)
                    .padding(.horizontal, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(active ? accent.opacity(0.14) : .white.opacity(0.03))
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var jCardBarcode: some View {
        let bars: [CGFloat] = [2.0, 1.0, 2.6, 1.0, 1.4, 2.2, 1.0, 1.8, 1.0, 2.4, 1.2, 1.6]
        return HStack(spacing: 1.4) {
            ForEach(Array(bars.enumerated()), id: \.offset) { _, w in
                Rectangle()
                    .fill(.white.opacity(0.34))
                    .frame(width: w, height: 12)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - Translucent Clamshell Inner Tray & Sliding Cassette

    private var clamshellInnerTray: some View {
        ZStack {
            // Clear smoked-polystyrene inner case back with molded twin spindle pins
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(white: 0.08).opacity(0.92))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.white.opacity(0.24), lineWidth: 1.1)
                }

            VStack(spacing: caseSize.height * 0.22) {
                spindlePost
                spindlePost
            }
            .opacity(0.65)

            // Miniature cassette lifting out of the tray and gliding right toward the deck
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
                        .strokeBorder(.white.opacity(0.35), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.55), radius: 14, x: 6, y: 6)
                .offset(
                    x: innerTapeSlidingOut ? slideOffset.width : 0,
                    y: innerTapeSlidingOut ? slideOffset.height : 0
                )
                .scaleEffect(innerTapeSlidingOut ? 0.94 : 1.0)
                .opacity(innerTapeSlidingOut ? 0.0 : 1.0)
        }
    }

    private var slideOffset: CGSize {
        switch slideDirection {
        case .towardLeading: CGSize(width: -caseSize.width * 0.95, height: -12)
        case .towardTrailing: CGSize(width: caseSize.width * 0.95, height: -12)
        case .towardTop: CGSize(width: 0, height: -caseSize.height * 0.90)
        case .towardBottom: CGSize(width: 0, height: caseSize.height * 0.90)
        }
    }

    private var spindlePost: some View {
        ZStack {
            Circle()
                .strokeBorder(.white.opacity(0.20), lineWidth: 2)
                .frame(width: 34, height: 34)
            Circle()
                .fill(Color.black.opacity(0.8))
                .frame(width: 14, height: 14)
        }
    }

    // MARK: - Acrylic Optics & Bottom Action Cluster

    private func acrylicCaseOverlay(width: CGFloat, height: CGFloat) -> some View {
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
                        colors: [.white.opacity(0.42), .white.opacity(0.12), .white.opacity(0.26)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.2
                )

            // Left vertical hinge spine bar + molded lugs
            VStack {
                RoundedRectangle(cornerRadius: 1.5).fill(.white.opacity(0.28)).frame(width: 3.5, height: 26)
                Spacer()
                RoundedRectangle(cornerRadius: 1.5).fill(.white.opacity(0.28)).frame(width: 3.5, height: 26)
            }
            .padding(.vertical, 36)
            .padding(.leading, 3.5)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: width, height: height)
        .allowsHitTesting(false)
    }

    private var actionBar: some View {
        HStack(spacing: 16) {
            // Tracklist flip toggle
            Button {
                toggleTracklist()
            } label: {
                Image(systemName: showingTracklist ? "photo" : "list.bullet")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.90))
                    .frame(width: 44, height: 44)
                    .background(Color(white: 0.14).opacity(0.94), in: Circle())
                    .overlay { Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.8) }
            }
            .buttonStyle(OneTapeDockPressStyle())
            .accessibilityLabel(showingTracklist ? "翻回封面" : "查看曲目表")
            .accessibilityIdentifier("duoInspector.flipTracklist")

            // Primary signature Braun orange Load-into-Deck button
            Button {
                triggerClamshellLoad(trackIndex: nil)
            } label: {
                Image(systemName: "play.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                    .offset(x: 1.5)
                    .frame(width: 54, height: 54)
                    .background(
                        LinearGradient(
                            colors: [Color(red: 0.99, green: 0.45, blue: 0.18), Color(red: 0.86, green: 0.28, blue: 0.10)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: Circle()
                    )
                    .overlay { Circle().strokeBorder(.white.opacity(0.32), lineWidth: 1) }
                    .shadow(color: accent.opacity(0.50), radius: 14, y: 5)
            }
            .buttonStyle(OneTapeDockPressStyle())
            .accessibilityLabel("装入右侧卡座并播放")
            .accessibilityIdentifier("duoInspector.load")

            // Dismiss back to spine rack
            Button {
                dismissWithFoldBack()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.86))
                    .frame(width: 44, height: 44)
                    .background(Color(white: 0.14).opacity(0.94), in: Circle())
                    .overlay { Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.8) }
            }
            .buttonStyle(OneTapeDockPressStyle())
            .accessibilityLabel("放回磁带架")
            .accessibilityIdentifier("duoInspector.close")
        }
    }

    // MARK: - Choreography Actions

    private func toggleTracklist() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.68)
        withAnimation(reduceMotion ? nil : .spring(response: 0.46, dampingFraction: 0.82)) {
            showingTracklist.toggle()
        }
    }

    private func triggerClamshellLoad(trackIndex: Int?) {
        guard phase == .presenting else { return }
        choreographyTask?.cancel()
        if reduceMotion {
            onBeginDeckSwap(collection, trackIndex)
            onDismiss()
            return
        }
        phase = .clamshellLoading
        UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.80)

        choreographyTask = Task { @MainActor in
            // Flip back to cover before opening the front clamshell door if viewing J-Card
            if showingTracklist {
                withAnimation(.easeOut(duration: 0.16)) { showingTracklist = false }
                try? await Task.sleep(for: .milliseconds(150))
                guard !Task.isCancelled else { return }
            }
            withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                clamshellOpen = true
            }
            try? await Task.sleep(for: .milliseconds(190))
            guard !Task.isCancelled else { return }
            // Launch coordinated right-deck swap while miniature tape glides toward the center hinge
            onBeginDeckSwap(collection, trackIndex)
            withAnimation(.timingCurve(0.22, 0.82, 0.32, 1.0, duration: 0.34)) {
                innerTapeSlidingOut = true
            }
            try? await Task.sleep(for: .milliseconds(360))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.20)) {
                clamshellOpen = false
                phase = .collapsing
            }
            try? await Task.sleep(for: .milliseconds(210))
            guard !Task.isCancelled else { return }
            onDismiss()
        }
    }

    private func dismissWithFoldBack() {
        guard phase == .presenting else { return }
        choreographyTask?.cancel()
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.58)
        if reduceMotion {
            onDismiss()
            return
        }
        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            phase = .collapsing
        }
        choreographyTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            onDismiss()
        }
    }
}
