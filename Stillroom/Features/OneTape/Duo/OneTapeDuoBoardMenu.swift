import SwiftUI

/// Compact unfolded-screen circuit board appearance popover mirroring
/// Cassette's `DuoOpenAppearanceMenu` (`boardColour`, `boardBlur`, `boardLights`,
/// and `libraryBoard`).
struct OneTapeDuoBoardMenu: View {
    @Binding var appearance: OneTapeAppearance
    let onDismiss: () -> Void

    private let accent = Color(red: 0.95, green: 0.50, blue: 0.20)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("展开电路板")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.95))
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                        .frame(width: 30, height: 30)
                        .background(.white.opacity(0.10), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关闭电路板外观面板")
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("板面配色")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 10)], spacing: 10) {
                    ForEach(OneTapeDuoBoardColor.allCases) { option in
                        let selected = appearance.duoBoardColor == option
                        let palette = OneTapeDuoBoardPalette(option)
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
                            appearance.duoBoardColor = option
                        } label: {
                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [palette.baseTop, palette.baseBottom],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(height: 36)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(selected ? accent : .white.opacity(0.16),
                                                          lineWidth: selected ? 2.0 : 0.8)
                                    }
                                Text(option.title)
                                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                                    .foregroundStyle(selected ? .white : .white.opacity(0.68))
                                    .lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("duoBoard.color.\(option.rawValue)")
                    }
                }
            }

            Divider().overlay(.white.opacity(0.10))

            VStack(spacing: 12) {
                toggleRow("电路电流光效", isOn: $appearance.duoBoardLights, id: "duoBoard.lights")
                toggleRow("电路板柔焦", isOn: $appearance.duoBoardBlur, id: "duoBoard.blur")
                toggleRow("磁带架电路板背景", isOn: $appearance.duoLibraryBoard, id: "duoBoard.library")
            }
        }
        .padding(18)
        .frame(width: 312)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 0.8)
        }
        .shadow(color: .black.opacity(0.55), radius: 24, y: 12)
        .preferredColorScheme(.dark)
        .accessibilityIdentifier("duoOpen.boardMenu")
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>, id: String) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white.opacity(0.90))
        }
        .tint(accent)
        .accessibilityIdentifier(id)
    }
}
