import SwiftUI
import UIKit

/// Pure direct-manipulation 3D acrylic cassette jewel-case inspector hovering over
/// the Left (Wide) / Top (Upright) unibody half with ZERO gray scrim and ZERO floating HUD buttons:
/// 1. **Tap 1 (in crate → `.presenting`)**: lifts out of `originRect` at `originPitch`,
///    rotates **+90° clockwise** (`-90° → 0°`) while banking in 3D (`+34° → 0°`) so the
///    thick album-colored hinged acrylic spine gleams into upright showcase pose.
/// 2. **Horizontal Drag (360° solid 3D cuboid spin)**: dragging left or right rotates a
///    true `54 pt`-thick 6-face Norelco cuboid (Front, Left Hinged Spine with vertical
///    title, Back Side A/B tracklist, Right Clamshell Opening Seam, and Top/Bottom clear
///    acrylic caps with subtle vertical pitch follow).
/// 3. **Tap 2 (on the upright cassette case)**: opens the clear front clamshell lid (`-112°`)
///    and launches the real styled cassette smoothly out of the left tray across the center
///    hinge fold right into the right-hand cassette bay!
/// 4. **Tap empty unibody outside**: rotates `-90°` counterclockwise and glides back into the crate.
struct OneTapeDuoCaseInspectorOverlay: View {
    enum SlideDirection: Sendable {
        case towardLeading
        case towardTrailing
        case towardTop
        case towardBottom
    }

    private enum Phase: Equatable {
        case seated
        case lifted
        case presenting
        case clamshellLoading
        case reversingRotate
        case collapsing
    }

    let appearance: OneTapeAppearance
    let collection: MusicCollection
    let tracks: [Track]
    let artwork: UIImage?
    let currentTrackID: String?
    let isCurrentCollection: Bool
    let isPlaying: Bool
    let originRect: CGRect
    var originPitch: CGFloat = 0
    let containerSize: CGSize
    var slideDirection: SlideDirection = .towardTrailing
    var isLightChassis: Bool = false
    var initiallyPresented: Bool = false
    var initiallyShowingTracklist: Bool = false
    var initialYawDegrees: Double? = nil
    var initialPitchDegrees: Double = 0
    let onBeginDeckSwap: (MusicCollection, Int?, CGRect) -> Void
    let onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: Phase
    @State private var flipDegrees: Double
    @State private var dragFlipDelta: Double = 0
    @State private var dragPitchDelta: Double = 0
    @State private var isDraggingFlip = false
    @State private var entryBankDegrees: Double = 0
    @State private var clamshellOpen = false
    @State private var tapeHasDeparted = false
    @State private var paneCanvasOrigin: CGPoint = .zero
    @State private var choreographyTask: Task<Void, Never>?

    init(
        appearance: OneTapeAppearance = OneTapeAppearance(),
        collection: MusicCollection,
        tracks: [Track],
        artwork: UIImage?,
        currentTrackID: String?,
        isCurrentCollection: Bool,
        isPlaying: Bool,
        originRect: CGRect,
        originPitch: CGFloat = 0,
        containerSize: CGSize,
        slideDirection: SlideDirection = .towardTrailing,
        isLightChassis: Bool = false,
        initiallyPresented: Bool = false,
        initiallyShowingTracklist: Bool = false,
        initialYawDegrees: Double? = nil,
        initialPitchDegrees: Double = 0,
        onBeginDeckSwap: @escaping (MusicCollection, Int?, CGRect) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.appearance = appearance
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
        self.isLightChassis = isLightChassis
        self.initiallyPresented = initiallyPresented
        self.initiallyShowingTracklist = initiallyShowingTracklist
        self.initialYawDegrees = initialYawDegrees
        self.initialPitchDegrees = initialPitchDegrees
        self.onBeginDeckSwap = onBeginDeckSwap
        self.onDismiss = onDismiss
        _phase = State(initialValue: initiallyPresented ? .presenting : .seated)
        let startYaw = initialYawDegrees ?? (initiallyShowingTracklist ? 180.0 : 0.0)
        _flipDegrees = State(initialValue: startYaw)
        _dragPitchDelta = State(initialValue: initialPitchDegrees)
    }

    private var palette: OneTapeCasePalette {
        OneTapeCasePalette.cached(for: artwork)
    }

    private var formatBadge: String {
        let mins = collection.duration / 60.0
        if mins <= 0 { return "C60" }
        if mins <= 46 { return "C46" }
        if mins <= 62 { return "C60" }
        if mins <= 92 { return "C90" }
        return "C120"
    }

    /// Authentic upright Norelco jewel-case aspect (`211.7 : 329 = 0.6435`).
    /// With zero bottom buttons, centers cleanly at full sculptural stature matching the right deck.
    private var caseSize: CGSize {
        let maxH = max(220, min(426, containerSize.height - 96))
        let maxW = max(154, min(274, containerSize.width - 78))
        let ratio: CGFloat = 0.6435
        let w = min(maxW, maxH * ratio)
        return CGSize(width: w, height: w / ratio)
    }

    /// Authentic thick Norelco case depth (~54–58 pt at full scale).
    private var caseDepth: CGFloat {
        caseSize.width * 0.215
    }

    private var cuboidCanvasSize: CGSize {
        CGSize(width: caseSize.width * 1.44, height: caseSize.height * 1.24)
    }

    /// Aligned vertically with the 1:1 right cassette deck midpoint for optical balance.
    private var targetCenter: CGPoint {
        CGPoint(x: containerSize.width * 0.5, y: containerSize.height * 0.5)
    }

    private var restingOriginCenter: CGPoint {
        originRect.width > 10 ? CGPoint(x: originRect.midX, y: originRect.midY) : targetCenter
    }

    private var seatedScale: CGFloat {
        guard originRect.width > 40, caseSize.height > 1 else { return 0.90 }
        return min(1.06, max(0.70, originRect.width / caseSize.height))
    }

    private var effectiveFlipDegrees: Double {
        flipDegrees + dragFlipDelta + entryBankDegrees
    }

    private var isShowingBack: Bool {
        let mod = effectiveFlipDegrees.truncatingRemainder(dividingBy: 360.0)
        let norm = mod < 0 ? mod + 360.0 : mod
        return norm >= 90.0 && norm <= 270.0
    }

    private var isSeatedOrCollapsing: Bool {
        phase == .seated || phase == .collapsing
    }

    private var currentRotationZ: Double {
        switch phase {
        case .seated, .lifted, .reversingRotate, .collapsing:
            return -90.0 // Horizontal in crate → rotates +90° clockwise to upright 0°
        case .presenting, .clamshellLoading:
            return 0.0
        }
    }

    private var currentPitchX: Double {
        switch phase {
        case .seated, .collapsing:
            return OneTapeCaseGeometry.shelfAngle(pitch: originPitch)
        case .lifted, .presenting, .clamshellLoading, .reversingRotate:
            return 0.0
        }
    }

    private var currentScale: CGFloat {
        switch phase {
        case .seated, .collapsing: seatedScale
        case .lifted: 1.04
        case .presenting, .clamshellLoading: 1.0
        case .reversingRotate: 0.98
        }
    }

    private var currentPosition: CGPoint {
        switch phase {
        case .seated, .collapsing:
            return restingOriginCenter
        case .lifted, .reversingRotate:
            return CGPoint(
                x: restingOriginCenter.x + (targetCenter.x - restingOriginCenter.x) * 0.45,
                y: restingOriginCenter.y + (targetCenter.y - restingOriginCenter.y) * 0.45
            )
        case .presenting, .clamshellLoading:
            return targetCenter
        }
    }

    var body: some View {
        let flipDeg = effectiveFlipDegrees
        let yawRad = flipDeg * .pi / 180.0
        let shadowWidthFactor = CGFloat(abs(cos(yawRad))) + CGFloat(abs(sin(yawRad))) * (caseDepth / max(1, caseSize.width))

        ZStack {
            // 1. Completely transparent tap-to-dismiss backdrop (zero gray/dark scrim)
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    guard phase == .presenting else { return }
                    dismissWithFoldBack()
                }
                .accessibilityLabel("放回磁带盒")
                .accessibilityIdentifier("duoInspector.scrim")

            // 2. Dynamic 3D-responsive grounded elliptical studio shadow cast directly onto the unibody
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    EllipticalGradient(
                        stops: [
                            .init(color: .black.opacity(isSeatedOrCollapsing ? 0.10 : (isLightChassis ? 0.34 : 0.56)), location: 0.0),
                            .init(color: .black.opacity(isSeatedOrCollapsing ? 0.04 : (isLightChassis ? 0.15 : 0.28)), location: 0.62),
                            .init(color: .clear, location: 1.0)
                        ],
                        center: .center,
                        startRadiusFraction: 0.0,
                        endRadiusFraction: 0.54
                    )
                )
                .frame(
                    width: max(caseDepth * 1.4, caseSize.width * shadowWidthFactor * 1.18),
                    height: caseSize.height * 1.08
                )
                .rotationEffect(.degrees(currentRotationZ))
                .scaleEffect(currentScale)
                .position(
                    x: currentPosition.x + 8 + CGFloat(sin(yawRad)) * 10,
                    y: currentPosition.y + 18
                )
                .opacity(phase == .collapsing ? 0 : 1)
                .allowsHitTesting(false)

            // 3. Solid 6-face 3D Acrylic Cuboid Jewel Box (Front / 54pt Spine / Back A&B / Clamshell Edge / Caps)
            ZStack {
                if phase == .clamshellLoading {
                    OneTapeDuoCaseClamshellTray(
                        appearance: appearance,
                        collection: collection,
                        tracks: tracks,
                        palette: palette,
                        caseSize: caseSize,
                        tapeHasDeparted: tapeHasDeparted
                    )
                    .frame(width: caseSize.width, height: caseSize.height)
                }

                Group {
                    if phase == .clamshellLoading {
                        // Hinge the clear front acrylic lid open around its left spine to release the tape
                        OneTapeDuoCaseFrontView(
                            collection: collection,
                            trackCount: tracks.count,
                            artwork: artwork,
                            palette: palette,
                            isCurrentCollection: isCurrentCollection,
                            isPlaying: isPlaying,
                            formatBadge: formatBadge,
                            caseSize: caseSize,
                            specularShift: clamshellOpen ? 0.24 : 0
                        )
                        .rotation3DEffect(
                            .degrees(clamshellOpen ? -112 : 0),
                            axis: (x: 0, y: 1, z: 0),
                            anchor: .leading,
                            perspective: 0.48
                        )
                    } else {
                        OneTapeDuoCaseCuboidView(
                            yawDegrees: flipDeg,
                            pitchDegrees: dragPitchDelta,
                            caseSize: caseSize,
                            depth: caseDepth,
                            canvasSize: cuboidCanvasSize,
                            collection: collection,
                            palette: palette,
                            formatBadge: formatBadge,
                            isDarkCassetteShell: appearance.tapeStyle.usesLightInk
                        ) { glareShift in
                            OneTapeDuoCaseFrontView(
                                collection: collection,
                                trackCount: tracks.count,
                                artwork: artwork,
                                palette: palette,
                                isCurrentCollection: isCurrentCollection,
                                isPlaying: isPlaying,
                                formatBadge: formatBadge,
                                caseSize: caseSize,
                                specularShift: glareShift
                            )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                // Tap 2 on the upright front case -> move cassette from Left into Right deck
                                guard phase == .presenting, !isDraggingFlip else { return }
                                triggerCrossFoldLoad(trackIndex: nil)
                            }
                        } back: { glareShift in
                            OneTapeDuoCaseBackView(
                                collection: collection,
                                tracks: tracks,
                                artwork: artwork,
                                palette: palette,
                                currentTrackID: currentTrackID,
                                isPlaying: isPlaying,
                                formatBadge: formatBadge,
                                caseSize: caseSize,
                                specularShift: glareShift,
                                onSelectTrack: { index in
                                    triggerCrossFoldLoad(trackIndex: index)
                                },
                                onTapCaseToLoad: {
                                    triggerCrossFoldLoad(trackIndex: nil)
                                }
                            )
                        }
                    }
                }
            }
            .frame(width: cuboidCanvasSize.width, height: cuboidCanvasSize.height)
            .rotationEffect(.degrees(currentRotationZ))
            .scaleEffect(currentScale)
            .rotation3DEffect(.degrees(currentPitchX), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
            .opacity(phase == .collapsing ? 0.10 : 1.0)
            .position(currentPosition)
            .simultaneousGesture(interactive3DCuboidGesture)
            .accessibilityLabel("\(collection.title)，左右滑动3D旋转翻面查看A/B曲目，再次轻点将磁带放入右侧卡座")
            .accessibilityIdentifier("duoInspector.caseBox")
        }
        .frame(width: containerSize.width, height: containerSize.height)
        .background {
            GeometryReader { paneGeo in
                let origin = paneGeo.frame(in: .named("duoOpenCanvas")).origin
                Color.clear
                    .onAppear { paneCanvasOrigin = origin }
                    .onChange(of: containerSize) { _, _ in paneCanvasOrigin = origin }
            }
        }
        .onAppear {
            guard !initiallyPresented else { return }
            runEntranceChoreography()
        }
        .onDisappear {
            choreographyTask?.cancel()
            choreographyTask = nil
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("duoInspector.overlay")
    }

    // MARK: - Free 360° 3D Cuboid Drag Gesture (Yaw + Gentle Pitch)

    private var interactive3DCuboidGesture: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .local)
            .onChanged { value in
                guard phase == .presenting else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                if !isDraggingFlip {
                    // Preserve smooth vertical scrolling inside the Side A/B tracklist
                    guard abs(dx) > abs(dy) * 1.15 else { return }
                    isDraggingFlip = true
                }
                // Free continuous 360° Y-spin so dragging left reveals the right clamshell seam
                // and dragging right reveals the thick album-colored hinged spine!
                dragFlipDelta = Double(dx) * 0.88
                // Subtle vertical hand-tilt exposes top & bottom translucent acrylic end caps
                dragPitchDelta = max(-12.0, min(12.0, Double(-dy) * 0.14))
            }
            .onEnded { value in
                guard isDraggingFlip else { return }
                isDraggingFlip = false
                let currentTotal = flipDegrees + dragFlipDelta
                let predictedTotal = flipDegrees + Double(value.predictedEndTranslation.width) * 0.65
                // Snap cleanly to the nearest 180° face (Front or Back) without jarring unwinds
                let projected = abs(value.predictedEndTranslation.width - value.translation.width) > 36
                    ? predictedTotal : currentTotal
                let targetMultiple = (projected / 180.0).rounded() * 180.0
                let crossedFace = Int(abs(targetMultiple - flipDegrees).rounded()) >= 90
                if crossedFace {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.72)
                }
                withAnimation(reduceMotion ? nil : .spring(response: 0.48, dampingFraction: 0.78)) {
                    flipDegrees = targetMultiple
                    dragFlipDelta = 0
                    dragPitchDelta = 0
                }
            }
    }

    // MARK: - Tap 1 Entrance · Tap 2 Cross-Fold Transfer · Dismiss

    private func runEntranceChoreography() {
        choreographyTask?.cancel()
        if reduceMotion {
            phase = .presenting
            return
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.62)
        choreographyTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(20))
            guard !Task.isCancelled else { return }

            // Stage 1: Pull forward out of crate and bank 3D yaw (+34°) exposing the 54pt acrylic spine
            withAnimation(.timingCurve(0.20, 0.86, 0.30, 1.0, duration: 0.24)) {
                phase = .lifted
                entryBankDegrees = 34
            }
            try? await Task.sleep(for: .milliseconds(210))
            guard !Task.isCancelled else { return }

            // Stage 2: Weighted +90° clockwise rotation (-90° → 0°) into solid upright showcase
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.72)
            withAnimation(.spring(response: 0.50, dampingFraction: 0.78)) {
                phase = .presenting
                entryBankDegrees = 0
            }
            choreographyTask = nil
        }
    }

    private func triggerCrossFoldLoad(trackIndex: Int?) {
        guard phase == .presenting else { return }
        choreographyTask?.cancel()
        let launchRect = CGRect(
            x: paneCanvasOrigin.x + targetCenter.x - caseSize.width * 0.5,
            y: paneCanvasOrigin.y + targetCenter.y - caseSize.height * 0.5,
            width: caseSize.width,
            height: caseSize.height
        )

        if reduceMotion {
            onBeginDeckSwap(collection, trackIndex, launchRect)
            onDismiss()
            return
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.82)

        choreographyTask = Task { @MainActor in
            // If user tapped on the Back Side A/B, spin cleanly back to the nearest Front multiple first
            if isShowingBack {
                let nearestFront = (flipDegrees / 360.0).rounded() * 360.0
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    flipDegrees = nearestFront
                    dragFlipDelta = 0
                    dragPitchDelta = 0
                }
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
            }

            phase = .clamshellLoading
            // 1. Swing the clear front acrylic lid open (-112°) exposing the seated cassette
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                clamshellOpen = true
            }
            try? await Task.sleep(for: .milliseconds(175))
            guard !Task.isCancelled else { return }

            // 2. Lift the real cassette out of the left tray and launch it across the fold into the right deck!
            tapeHasDeparted = true
            onBeginDeckSwap(collection, trackIndex, launchRect)

            // 3. Close the now-empty acrylic lid and fold it gracefully back into the left crate
            try? await Task.sleep(for: .milliseconds(210))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.20)) {
                clamshellOpen = false
                phase = .collapsing
            }
            try? await Task.sleep(for: .milliseconds(220))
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
        choreographyTask = Task { @MainActor in
            if isShowingBack {
                let nearestFront = (flipDegrees / 360.0).rounded() * 360.0
                withAnimation(.easeOut(duration: 0.22)) {
                    flipDegrees = nearestFront
                    dragFlipDelta = 0
                    dragPitchDelta = 0
                }
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled else { return }
            }
            // Reverse 90° counterclockwise (0° → -90°) with subtle 3D spine bank
            withAnimation(.timingCurve(0.32, 0.0, 0.22, 1.0, duration: 0.24)) {
                phase = .reversingRotate
                entryBankDegrees = 22
            }
            try? await Task.sleep(for: .milliseconds(210))
            guard !Task.isCancelled else { return }
            // Tilt back to crate pitch & settle smoothly into original slot
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                phase = .collapsing
                entryBankDegrees = 0
            }
            try? await Task.sleep(for: .milliseconds(270))
            guard !Task.isCancelled else { return }
            onDismiss()
        }
    }
}
