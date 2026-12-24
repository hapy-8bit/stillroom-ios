import SwiftUI

/// Machined obsidian-titanium collector's hardware plate for One Cassette Pro.
/// Echoes the spun-aluminum cassette reels and Braun signal-orange accents of
/// the main player rather than using generic gold/brown VIP card gradients.
struct OneTapeProCard: View {
    let isPro: Bool
    let proPrice: String?
    let proStatus: String
    let purchaseIssue: String?
    let purchasesBusy: Bool
    let isRestoringPurchases: Bool
    let onStudio: () -> Void
    let onRestorePurchases: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let signalOrange = Color(red: 0.945, green: 0.415, blue: 0.145)
    private let emerald = Color(red: 0.44, green: 0.84, blue: 0.54)
    private let alabaster = Color(red: 0.955, green: 0.958, blue: 0.942)

    var body: some View {
        ZStack(alignment: .topLeading) {
            plateBackdrop

            VStack(alignment: .leading, spacing: 0) {
                headerRow

                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("One Cassette")
                            .font(.custom("InstrumentSerif-Italic", size: 31))
                            .tracking(-0.4)
                            .foregroundStyle(alabaster)
                            .lineLimit(1)
                            .minimumScaleFactor(0.84)

                        Text(isPro ? "全系磁带壳体、材质与暗底屏已解锁" : "解锁全系壳体、材质、暗底屏与印花")
                            .font(.system(size: 12.2, weight: .regular))
                            .foregroundStyle(.white.opacity(0.52))
                            .lineLimit(1)
                            .minimumScaleFactor(0.88)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    MachinedReelMedallion(
                        accent: isPro ? emerald : signalOrange,
                        reducedMotion: reduceMotion
                    )
                    .frame(width: 62, height: 62)
                    .allowsHitTesting(false)
                }
                .padding(.top, 11)

                // Etched machined seam separating the hardware nameplate from the action bar.
                VStack(spacing: 0) {
                    Rectangle().fill(.black.opacity(0.52)).frame(height: 0.7)
                    Rectangle().fill(.white.opacity(0.075)).frame(height: 0.5)
                }
                .padding(.top, 14)
                .padding(.bottom, 12)

                actionRow

                if let purchaseIssue {
                    Text(purchaseIssue)
                        .font(.system(size: 11.5))
                        .foregroundStyle(signalOrange.opacity(0.92))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)
                } else if !isPro, proStatus == "正在检查购买状态" {
                    Text("正在同步 App Store 购买状态…")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.36))
                        .padding(.top, 6)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 15)
            .padding(.bottom, 15)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.20), location: 0.0),
                            .init(color: .white.opacity(0.08), location: 0.42),
                            .init(color: .white.opacity(0.04), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.75
                )
        }
        .shadow(color: .black.opacity(0.42), radius: 14, y: 7)
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: 7) {
            Text("PRO")
                .font(.custom("GeistMono-Regular", fixedSize: 8.8))
                .fontWeight(.bold)
                .tracking(1.0)
                .foregroundStyle(Color(red: 0.06, green: 0.06, blue: 0.06))
                .padding(.horizontal, 5.5)
                .padding(.vertical, 2.0)
                .background(isPro ? emerald : signalOrange, in: RoundedRectangle(cornerRadius: 3.5, style: .continuous))

            Text("STUDIO EDITION")
                .font(.custom("GeistMono-Regular", fixedSize: 9.5))
                .tracking(1.8)
                .foregroundStyle(.white.opacity(0.46))

            Spacer(minLength: 6)

            HStack(spacing: 5) {
                Circle()
                    .fill(isPro ? emerald : signalOrange)
                    .frame(width: 4.5, height: 4.5)
                    .shadow(color: (isPro ? emerald : signalOrange).opacity(0.75), radius: 3)
                Text(isPro ? "已解锁" : OneTapePaymentPlan.billingLabel)
                    .font(.custom("GeistMono-Regular", fixedSize: 9.5))
                    .tracking(0.6)
                    .foregroundStyle(.white.opacity(0.58))
            }
            .accessibilityIdentifier("settings.proStatus")
        }
    }

    private var actionRow: some View {
        HStack(spacing: 12) {
            Button(action: onStudio) {
                HStack(spacing: 6) {
                    Text(primaryButtonTitle)
                        .font(.system(size: 13.5, weight: .semibold))
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10.5, weight: .bold))
                }
                .foregroundStyle(Color(red: 0.06, green: 0.065, blue: 0.068))
                .padding(.horizontal, 18)
                .frame(minHeight: 37)
                .background(
                    LinearGradient(
                        colors: [alabaster, Color(red: 0.875, green: 0.882, blue: 0.875)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    in: Capsule()
                )
                .overlay {
                    Capsule().strokeBorder(.white.opacity(0.65), lineWidth: 0.5)
                }
                .shadow(color: .black.opacity(0.32), radius: 6, y: 3)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.studio")

            Spacer(minLength: 4)

            Button(action: onRestorePurchases) {
                HStack(spacing: 5) {
                    if isRestoringPurchases {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(signalOrange)
                    }
                    Text(isRestoringPurchases ? "恢复中" : "恢复购买")
                        .font(.system(size: 12.5, weight: .medium))
                }
                .foregroundStyle(.white.opacity(0.50))
                .padding(.horizontal, 10)
                .frame(minHeight: 37)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(purchasesBusy)
            .accessibilityIdentifier("settings.restorePurchases")
        }
    }

    private var primaryButtonTitle: String {
        if isPro { return "浏览全部外观" }
        if let proPrice, !proPrice.isEmpty { return "升级 Pro · \(proPrice)" }
        return "探索 Pro 权益"
    }

    private var plateBackdrop: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: Color(red: 0.125, green: 0.130, blue: 0.135), location: 0.0),
                    .init(color: Color(red: 0.088, green: 0.092, blue: 0.096), location: 0.52),
                    .init(color: Color(red: 0.065, green: 0.068, blue: 0.072), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Crisp studio overhead sheen across the machined top edge.
            LinearGradient(
                stops: [
                    .init(color: .white.opacity(0.065), location: 0.0),
                    .init(color: .clear, location: 0.34)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            // Cool metallic ambient lift behind the right-hand spun aluminum reel.
            RadialGradient(
                colors: [
                    Color.white.opacity(0.085),
                    Color.white.opacity(0.02),
                    .clear
                ],
                center: UnitPoint(x: 0.84, y: 0.44),
                startRadius: 4,
                endRadius: 118
            )
        }
    }
}

/// Sculpted miniature spun-aluminum cassette reel medallion recessed inside a
/// dark titanium well, echoing the physical metal reels on the player face.
private struct MachinedReelMedallion: View {
    let accent: Color
    let reducedMotion: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reducedMotion)) { timeline in
            let degrees = reducedMotion ? 18.0 : timeline.date.timeIntervalSinceReferenceDate * 10.0
            ZStack {
                // Recessed obsidian well.
                Circle()
                    .fill(Color(red: 0.038, green: 0.041, blue: 0.044))
                    .overlay {
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.black.opacity(0.75), .white.opacity(0.16)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.9
                            )
                    }

                // Brushed anisotropic spun-aluminum flange.
                Circle()
                    .fill(
                        AngularGradient(
                            stops: [
                                .init(color: Color(white: 0.84), location: 0.00),
                                .init(color: Color(white: 0.42), location: 0.14),
                                .init(color: Color(white: 0.25), location: 0.26),
                                .init(color: Color(white: 0.68), location: 0.42),
                                .init(color: Color(white: 0.90), location: 0.52),
                                .init(color: Color(white: 0.44), location: 0.66),
                                .init(color: Color(white: 0.27), location: 0.78),
                                .init(color: Color(white: 0.72), location: 0.92),
                                .init(color: Color(white: 0.84), location: 1.00)
                            ],
                            center: .center,
                            angle: .degrees(24)
                        )
                    )
                    .padding(4.5)
                    .overlay {
                        Circle()
                            .strokeBorder(.white.opacity(0.35), lineWidth: 0.6)
                            .padding(4.5)
                    }

                // Rotating reel aperture cutouts, lathe grooves & precision hub teeth.
                Canvas { context, size in
                    let cx = size.width * 0.5
                    let cy = size.height * 0.5
                    let flangeR = size.width * 0.5 - 4.5
                    let hubOuterR = flangeR * 0.43
                    let spindleR = flangeR * 0.25

                    // Subtle machined concentric lathe rings.
                    for frac in [0.84, 0.66] {
                        let r = flangeR * frac
                        context.stroke(
                            Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)),
                            with: .color(.black.opacity(0.18)),
                            lineWidth: 0.5
                        )
                    }

                    // 3 classic Nab-style rounded sector cutouts rotating on the metal flange.
                    let baseAngle = degrees * .pi / 180.0
                    for idx in 0..<3 {
                        let start = baseAngle + Double(idx) * (2.0 * .pi / 3.0)
                        let span = 0.58
                        let rIn = flangeR * 0.52
                        let rOut = flangeR * 0.82
                        var cutout = Path()
                        cutout.addArc(center: CGPoint(x: cx, y: cy), radius: rOut,
                                      startAngle: .radians(start), endAngle: .radians(start + span), clockwise: false)
                        cutout.addArc(center: CGPoint(x: cx, y: cy), radius: rIn,
                                      startAngle: .radians(start + span), endAngle: .radians(start), clockwise: true)
                        cutout.closeSubpath()
                        context.fill(cutout, with: .color(Color(red: 0.045, green: 0.048, blue: 0.052)))
                        context.stroke(cutout, with: .color(.black.opacity(0.45)), lineWidth: 0.6)

                        // Tiny machined bolt pin between cutouts.
                        let pinAngle = start + span + 0.75
                        let pinR = flangeR * 0.68
                        let px = cx + CGFloat(cos(pinAngle)) * pinR
                        let py = cy + CGFloat(sin(pinAngle)) * pinR
                        let isAccentPin = idx == 0
                        let pinRect = CGRect(x: px - 1.5, y: py - 1.5, width: 3.0, height: 3.0)
                        context.fill(
                            Path(ellipseIn: pinRect),
                            with: .color(isAccentPin ? accent : Color(white: 0.16))
                        )
                    }

                    // Dark anodized center collar.
                    context.fill(
                        Path(ellipseIn: CGRect(x: cx - hubOuterR, y: cy - hubOuterR,
                                               width: hubOuterR * 2, height: hubOuterR * 2)),
                        with: .color(Color(red: 0.10, green: 0.105, blue: 0.112))
                    )
                    context.stroke(
                        Path(ellipseIn: CGRect(x: cx - hubOuterR, y: cy - hubOuterR,
                                               width: hubOuterR * 2, height: hubOuterR * 2)),
                        with: .color(.white.opacity(0.28)),
                        lineWidth: 0.7
                    )

                    // 6 cassette sprocket teeth inside the dark center collar.
                    for tooth in 0..<6 {
                        let rad = baseAngle + Double(tooth) * (.pi / 3.0)
                        var line = Path()
                        line.move(to: CGPoint(x: cx + CGFloat(cos(rad)) * spindleR,
                                              y: cy + CGFloat(sin(rad)) * spindleR))
                        line.addLine(to: CGPoint(x: cx + CGFloat(cos(rad)) * (hubOuterR - 1.5),
                                                 y: cy + CGFloat(sin(rad)) * (hubOuterR - 1.5)))
                        context.stroke(line, with: .color(.white.opacity(0.75)),
                                       style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                    }

                    // Center dark spindle bore.
                    context.fill(
                        Path(ellipseIn: CGRect(x: cx - spindleR, y: cy - spindleR,
                                               width: spindleR * 2, height: spindleR * 2)),
                        with: .color(Color(red: 0.032, green: 0.035, blue: 0.038))
                    )
                }
            }
        }
    }
}
