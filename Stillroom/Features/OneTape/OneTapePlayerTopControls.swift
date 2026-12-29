import SwiftUI

/// Top-trailing floating glass HUD action cluster on the Player page:
/// Lyrics J-Card, 3D Tape Flip, and Settings. Hidden completely when HUD is closed.
struct OneTapePlayerTopControls: View {
    let isVisible: Bool
    let isTapeFlipped: Bool
    let supportsFlip: Bool
    let hasTrack: Bool
    let reducedMotion: Bool
    var showsBoardMenu: Bool = false
    let onLyrics: () -> Void
    let onFlipTape: () -> Void
    var onBoardMenu: () -> Void = {}
    let onSettings: () -> Void

    private let accent = Color(red: 0.95, green: 0.50, blue: 0.20)

    var body: some View {
        HStack(spacing: 10) {
            if showsBoardMenu {
                Button(action: onBoardMenu) {
                    Image(systemName: "cpu")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                        .frame(width: 50, height: 50)
                        .modifier(OneTapeGlassSurface(shape: Circle()))
                        .contentShape(Circle())
                }
                .buttonStyle(OneTapeDockPressStyle())
                .accessibilityLabel("展开电路板外观")
                .accessibilityIdentifier("nav.duoBoard")
            }

            if hasTrack {
                Button(action: onLyrics) {
                    Image(systemName: "text.quote")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(.white.opacity(0.70))
                        .frame(width: 50, height: 50)
                        .modifier(OneTapeGlassSurface(shape: Circle()))
                        .contentShape(Circle())
                }
                .buttonStyle(OneTapeDockPressStyle())
                .accessibilityLabel("歌词")
                .accessibilityIdentifier("nav.lyrics")
            }

            if supportsFlip {
                Button(action: onFlipTape) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(isTapeFlipped ? accent : .white.opacity(0.70))
                        .frame(width: 50, height: 50)
                        .modifier(OneTapeGlassSurface(shape: Circle()))
                        .contentShape(Circle())
                }
                .buttonStyle(OneTapeDockPressStyle())
                .accessibilityLabel(isTapeFlipped ? "翻回磁带正面" : "翻转磁带看 B 面曲目")
                .accessibilityIdentifier("nav.flipTape")
            }

            Button(action: onSettings) {
                ZStack {
                    Image(systemName: "hexagon").font(.system(size: 22, weight: .medium))
                    Circle().stroke(lineWidth: 1.5).frame(width: 9, height: 9)
                }
                .foregroundStyle(.white.opacity(0.65))
                .frame(width: 50, height: 50)
                .modifier(OneTapeGlassSurface(shape: Circle()))
                .contentShape(Circle())
            }
            .buttonStyle(OneTapeDockPressStyle())
            .accessibilityLabel("设置")
            .accessibilityIdentifier("nav.settings")
        }
        .scaleEffect(isVisible || reducedMotion ? 1 : 0.88)
        .opacity(isVisible ? 1 : 0)
        .allowsHitTesting(isVisible)
        .accessibilityHidden(!isVisible)
        .animation(
            reducedMotion ? nil : .spring(response: isVisible ? 0.34 : 0.22, dampingFraction: 0.88),
            value: isVisible
        )
    }
}

struct OneTapeGlassSurface<S: InsettableShape>: ViewModifier {
    let shape: S

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(.black.opacity(0.4)), in: shape)
        } else {
            content.background(.ultraThinMaterial, in: shape)
                .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 0.7))
        }
    }
}
