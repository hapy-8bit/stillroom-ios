import SwiftUI
import UIKit

/// Interactive 3D cassette jewel-case inspector hovering over the left (Wide) / top (Upright)
/// companion pane with full multi-stage physical choreography:
/// 1. **Lift out of crate (`.seated` → `.lifted`)**: mounts horizontally (`-90°`, matching
///    Cover-Left / J-Card-Right crate orientation) at `originRect` tilted at `originPitch`,
///    then pulls forward and stands perpendicular to the viewer (`pitchX → 0°`).
/// 2. **90° Clockwise Rotation (`.lifted` → `.presenting`)**: swings `+90°` clockwise
///    (`-90° → 0°`) into upright portrait (Cover Top, J-Card Bottom) with subtle 3D banking
///    so the album-cover-tinted acrylic side wall gleams across the turn.
/// 3. **Interactive 3D Flip (`0° ↔ 180°`)**: users can drag left/right directly on the case
///    OR tap the cover / flip button to spin the solid 3D jewel box (revealing the cover-colored
///    acrylic spine wall at `90°`) to the **Side A / Side B J-Card tracklist** on the back.
/// 4. **Clamshell Cross-Fold Load**: tapping Play or any Side A/B track flips frontward if
///    needed, swings the front lid open `-104°`, and glides the tape across the fold into the deck.
/// 5. **Reverse Fold-Back**: flips back to front, rotates `-90°` counterclockwise, pitches back
///    to `originPitch`, and settles into `originRect`.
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
    let onBeginDeckSwap: (MusicCollection, Int?) -> Void
    let onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: Phase
    @State private var flipDegrees: Double
    @State private var dragFlipDelta: Double = 0
    @State private var isDraggingFlip = false
    @State private var entryBankDegrees: Double = 0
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
        slideDirection: SlideDirection = .towardTrailing,
        isLightChassis: Bool = false,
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
        self.isLightChassis = isLightChassis
        self.initiallyPresented = initiallyPresented
        self.initiallyShowingTracklist = initiallyShowingTracklist
        self.onBeginDeckSwap = onBeginDeckSwap
        self.onDismiss = onDismiss
        _phase = State(initialValue: initiallyPresented ? .presenting : .seated)
        _flipDegrees = State(initialValue: initiallyShowingTracklist ? 180 : 0)
    }

    private let accent = Color(red: 0.96, green: 0.36, blue: 0.16)

    private var palette: OneTapeCasePalette {
        OneTapeCasePalette(artwork: artwork)
    }

    private var formatBadge: String {
        let mins = collection.duration / 60.0
        if mins <= 0 { return "C60" }
        if mins <= 46 { return "C46" }
        if mins <= 62 { return "C60" }
        if mins <= 92 { return "C90" }
        return "C120"
    }

    private var caseSize: CGSize {
        // Authentic upright Norelco jewel-case aspect (`211.7 : 329 = 0.6435`), sized cleanly
        // inside both Wide left half (`475.5 × 669`) and Upright top half (`669 × 475.5`).
        let maxH = max(210, min(378, containerSize.height - 132))
        let maxW = max(148, min(244, containerSize.width - 76))
        let ratio: CGFloat = 0.6435
        let w = min(maxW, maxH * ratio)
        return CGSize(width: w, height: w / ratio)
    }

    private var targetCenter: CGPoint {
        CGPoint(x: containerSize.width * 0.5, y: containerSize.height * 0.445)
    }

    private var restingOriginCenter: CGPoint {
        originRect.width > 10 ? CGPoint(x: originRect.midX, y: originRect.midY) : targetCenter
    }

    /// Match the horizontal crate card's width (`originRect.width`) when rotated `-90°`.
    private var seatedScale: CGFloat {
        guard originRect.width > 40, caseSize.height > 1 else { return 0.92 }
        return min(1.06, max(0.72, originRect.width / caseSize.height))
    }

    private var isShowingBack: Bool {
        let norm = ((effectiveFlipDegrees.truncatingRemainder(dividingBy: 360)) + 360)
            .truncatingRemainder(dividingBy: 360)
        return norm >= 90 && norm <= 270
    }

    private var effectiveFlipDegrees: Double {
        let raw = flipDegrees + dragFlipDelta + entryBankDegrees
        return raw
    }

    private var isSeatedOrCollapsing: Bool {
        phase == .seated || phase == .collapsing
    }

    private var currentRotationZ: Double {
        switch phase {
        case .seated, .lifted, .reversingRotate, .collapsing:
            return -90.0 // Horizontal: Cover LEFT, J-Card RIGHT (rotates +90° clockwise to 0°!)
        case .presenting, .clamshellLoading:
            return 0.0   // Upright: Cover TOP, J-Card BOTTOM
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
            // Pull forward midway toward center during the lift & clockwise 90° turn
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
        let edgeSin = abs(sin(flipDeg * .pi / 180.0))
        let spineThickness = CGFloat(edgeSin) * 24.0
        let liveGlareShift = CGFloat(sin(flipDeg * .pi / 180.0)) * 0.24

        ZStack {
            // Transparent dismiss backdrop (zero gray/dark scrim) so the continuous unibody
            // chassis stays 100% seamless across both halves while inspecting the floating case.
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    guard phase == .presenting else { return }
                    dismissWithFoldBack()
                }
                .accessibilityLabel("放回磁带盒")
                .accessibilityIdentifier("duoInspector.scrim")

            // Grounded soft elliptical studio shadow directly on the unibody beneath the lifted case
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    EllipticalGradient(
                        stops: [
                            .init(color: .black.opacity(isSeatedOrCollapsing ? 0.10 : (isLightChassis ? 0.34 : 0.56)), location: 0.0),
                            .init(color: .black.opacity(isSeatedOrCollapsing ? 0.04 : (isLightChassis ? 0.16 : 0.28)), location: 0.62),
                            .init(color: .clear, location: 1.0)
                        ],
                        center: .center,
                        startRadiusFraction: 0.0,
                        endRadiusFraction: 0.54
                    )
                )
                .frame(width: caseSize.width * 1.18, height: caseSize.height * 1.10)
                .rotationEffect(.degrees(currentRotationZ))
                .scaleEffect(currentScale)
                .position(x: currentPosition.x + 6, y: currentPosition.y + 18)
                .opacity(phase == .collapsing ? 0 : 1)
                .allowsHitTesting(false)

            // Solid 3D Upright Jewel Case with interactive Y-flip, visible colored spine edge,
            // clockwise 90° lift-out choreography, and clamshell cross-fold loader.
            ZStack {
                if phase == .clamshellLoading {
                    OneTapeDuoCaseClamshellTray(
                        palette: palette,
                        caseSize: caseSize,
                        slidingOut: innerTapeSlidingOut,
                        slideOffset: slideOffset
                    )
                }

                // 3D rotatable case body (Front Cover ↔ Colored Spine Wall ↔ Side A/B Back)
                ZStack {
                    if spineThickness > 1.2 && !clamshellOpen {
                        OneTapeDuoCaseSpineEdgeView(
                            title: collection.title,
                            palette: palette,
                            height: caseSize.height,
                            projectedThickness: spineThickness
                        )
                        .opacity(min(1.0, edgeSin * 1.45))
                    }

                    OneTapeDuoCaseFrontView(
                        collection: collection,
                        trackCount: tracks.count,
                        artwork: artwork,
                        palette: palette,
                        isCurrentCollection: isCurrentCollection,
                        isPlaying: isPlaying,
                        formatBadge: formatBadge,
                        caseSize: caseSize,
                        specularShift: liveGlareShift
                    )
                    .opacity(isShowingBack ? 0 : 1)
                    .allowsHitTesting(!isShowingBack)
                    .rotation3DEffect(.degrees(flipDeg), axis: (x: 0, y: 1, z: 0), perspective: 0.45)

                    OneTapeDuoCaseBackView(
                        collection: collection,
                        tracks: tracks,
                        artwork: artwork,
                        palette: palette,
                        currentTrackID: currentTrackID,
                        isPlaying: isPlaying,
                        formatBadge: formatBadge,
                        caseSize: caseSize,
                        specularShift: -liveGlareShift,
                        onSelectTrack: { index in
                            triggerClamshellLoad(trackIndex: index)
                        }
                    )
                    .opacity(isShowingBack ? 1 : 0)
                    .allowsHitTesting(isShowingBack)
                    .rotation3DEffect(.degrees(flipDeg - 180), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
                }
                .rotation3DEffect(
                    .degrees(clamshellOpen ? -104 : 0),
                    axis: (x: 0, y: 1, z: 0),
                    anchor: .leading,
                    perspective: 0.52
                )
            }
            .frame(width: caseSize.width, height: caseSize.height)
            .rotationEffect(.degrees(currentRotationZ))
            .scaleEffect(currentScale)
            .rotation3DEffect(.degrees(currentPitchX), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
            .opacity(phase == .collapsing ? 0.12 : 1.0)
            .position(currentPosition)
            .onTapGesture {
                guard phase == .presenting, !isShowingBack else { return }
                toggleFlip()
            }
            .simultaneousGesture(interactiveFlipGesture)

            // Bottom circular hardware action bar (Flip A/B · Load into Deck · Return)
            actionBar
                .position(
                    x: containerSize.width * 0.5,
                    y: min(containerSize.height - 40, targetCenter.y + caseSize.height * 0.5 + 42)
                )
                .opacity(phase == .presenting ? 1 : 0)
                .scaleEffect(phase == .presenting ? 1 : 0.88)
        }
        .frame(width: containerSize.width, height: containerSize.height)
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

    // MARK: - Interactive Horizontal Drag-to-Flip Gesture

    private var interactiveFlipGesture: some Gesture {
        DragGesture(minimumDistance: 14, coordinateSpace: .local)
            .onChanged { value in
                guard phase == .presenting else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                if !isDraggingFlip {
                    // Require clearly horizontal intent so vertical tracklist scroll stays effortless
                    guard abs(dx) > abs(dy) * 1.25 else { return }
                    isDraggingFlip = true
                }
                let rawDelta = Double(dx) * 0.92
                // Soft rubber-band beyond -28° .. 208°
                let candidate = flipDegrees + rawDelta
                if candidate < 0 {
                    dragFlipDelta = -flipDegrees + candidate * 0.28
                } else if candidate > 180 {
                    dragFlipDelta = (180 - flipDegrees) + (candidate - 180) * 0.28
                } else {
                    dragFlipDelta = rawDelta
                }
            }
            .onEnded { value in
                guard isDraggingFlip else { return }
                isDraggingFlip = false
                let predictedEnd = flipDegrees + Double(value.predictedEndTranslation.width) * 0.68
                let currentPos = flipDegrees + dragFlipDelta
                let targetFlip: Double = (predictedEnd > 90 || currentPos > 95) ? 180 : 0
                if targetFlip != flipDegrees {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.72)
                }
                withAnimation(reduceMotion ? nil : .spring(response: 0.44, dampingFraction: 0.78)) {
                    flipDegrees = targetFlip
                    dragFlipDelta = 0
                }
            }
    }

    // MARK: - Bottom Action Bar

    private var slideOffset: CGSize {
        switch slideDirection {
        case .towardLeading: CGSize(width: -caseSize.width * 0.95, height: -12)
        case .towardTrailing: CGSize(width: caseSize.width * 0.95, height: -12)
        case .towardTop: CGSize(width: 0, height: -caseSize.height * 0.90)
        case .towardBottom: CGSize(width: 0, height: caseSize.height * 0.90)
        }
    }

    private var actionOrbInk: Color {
        isLightChassis ? Color(white: 0.14) : Color.white.opacity(0.92)
    }

    private var actionOrbFill: LinearGradient {
        LinearGradient(
            colors: isLightChassis
                ? [Color.white.opacity(0.92), Color(white: 0.88).opacity(0.88)]
                : [Color(white: 0.20).opacity(0.92), Color(white: 0.11).opacity(0.94)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var actionBar: some View {
        HStack(spacing: 16) {
            // Flip Front ↔ Side A/B Back button
            Button {
                toggleFlip()
            } label: {
                Image(systemName: isShowingBack ? "photo" : "arrow.triangle.2.circlepath")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(actionOrbInk)
                    .frame(width: 44, height: 44)
                    .background(actionOrbFill, in: Circle())
                    .overlay {
                        Circle().strokeBorder(
                            isLightChassis ? Color.white.opacity(0.95) : palette.caseSideHighlight.opacity(0.45),
                            lineWidth: 0.95
                        )
                    }
                    .shadow(color: .black.opacity(isLightChassis ? 0.18 : 0.46), radius: 8, y: 3)
            }
            .buttonStyle(OneTapeDockPressStyle())
            .accessibilityLabel(isShowingBack ? "翻回封面" : "翻转看 A/B 面曲目表")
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
                    .overlay { Circle().strokeBorder(.white.opacity(0.36), lineWidth: 1) }
                    .shadow(color: accent.opacity(0.48), radius: 12, y: 5)
            }
            .buttonStyle(OneTapeDockPressStyle())
            .accessibilityLabel("装入右侧卡座并播放")
            .accessibilityIdentifier("duoInspector.load")

            // Dismiss back into crate
            Button {
                dismissWithFoldBack()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(actionOrbInk)
                    .frame(width: 44, height: 44)
                    .background(actionOrbFill, in: Circle())
                    .overlay {
                        Circle().strokeBorder(
                            isLightChassis ? Color.white.opacity(0.95) : Color.white.opacity(0.22),
                            lineWidth: 0.9
                        )
                    }
                    .shadow(color: .black.opacity(isLightChassis ? 0.18 : 0.46), radius: 8, y: 3)
            }
            .buttonStyle(OneTapeDockPressStyle())
            .accessibilityLabel("放回磁带架")
            .accessibilityIdentifier("duoInspector.close")
        }
    }

    // MARK: - Multi-Stage Physical Choreography

    private func runEntranceChoreography() {
        choreographyTask?.cancel()
        if reduceMotion {
            phase = .presenting
            return
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.62)
        choreographyTask = Task { @MainActor in
            // Commit seated horizontal crate pose for 1 frame before starting lift motion
            try? await Task.sleep(for: .milliseconds(20))
            guard !Task.isCancelled else { return }

            // Stage 1: Pull forward out of the 3D crate and pitch upright facing the user
            withAnimation(.timingCurve(0.20, 0.86, 0.30, 1.0, duration: 0.24)) {
                phase = .lifted
                entryBankDegrees = -16
            }
            try? await Task.sleep(for: .milliseconds(210))
            guard !Task.isCancelled else { return }

            // Stage 2: Weighted 90° clockwise rotation (-90° → 0°) into upright jewel case
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.72)
            withAnimation(.spring(response: 0.48, dampingFraction: 0.78)) {
                phase = .presenting
                entryBankDegrees = 0
            }
            choreographyTask = nil
        }
    }

    private func toggleFlip() {
        guard phase == .presenting else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.72)
        let target: Double = flipDegrees >= 90 ? 0 : 180
        withAnimation(reduceMotion ? nil : .spring(response: 0.50, dampingFraction: 0.80)) {
            flipDegrees = target
            dragFlipDelta = 0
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
            if flipDegrees >= 90 {
                withAnimation(.easeOut(duration: 0.22)) {
                    flipDegrees = 0
                    dragFlipDelta = 0
                }
                try? await Task.sleep(for: .milliseconds(210))
                guard !Task.isCancelled else { return }
            }
            withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                clamshellOpen = true
            }
            try? await Task.sleep(for: .milliseconds(190))
            guard !Task.isCancelled else { return }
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
        choreographyTask = Task { @MainActor in
            if flipDegrees >= 90 {
                withAnimation(.easeOut(duration: 0.22)) {
                    flipDegrees = 0
                    dragFlipDelta = 0
                }
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled else { return }
            }
            // Stage 1 reverse: rotate 90° counterclockwise (0° → -90°) back to horizontal
            withAnimation(.timingCurve(0.32, 0.0, 0.22, 1.0, duration: 0.24)) {
                phase = .reversingRotate
                entryBankDegrees = -12
            }
            try? await Task.sleep(for: .milliseconds(210))
            guard !Task.isCancelled else { return }
            // Stage 2 reverse: tilt back to originPitch & slide straight back into crate slot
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
