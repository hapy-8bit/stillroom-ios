import Foundation

/// Unified 3-family screen taxonomy pairing classic reflective pixel readouts,
/// reflective-LCD companion characters, and five zero-bitmap obsidian instruments.
enum OneTapeScreenCategory: String, CaseIterable, Identifiable, Sendable {
    case readout
    case companion
    case obsidian

    var id: String { rawValue }

    var title: String {
        switch self {
        case .readout: "经典读数"
        case .companion: "陪伴角色"
        case .obsidian: "暗底精密屏"
        }
    }

    var subtitle: String {
        switch self {
        case .readout: "原版浅灰反射像素屏"
        case .companion: "浅灰反射液晶 · 真鼓点驱动与双击互动"
        case .obsidian: "黑曜石玻璃 · 零位图真实声学矢量"
        }
    }

    var allStyles: [OneTapeAppearance.ScreenStyle] {
        switch self {
        case .readout: [.lcd, .lyrics]
        case .companion: [.listener, .cat]
        case .obsidian: [.meters, .waterfall, .dunes, .oscilloscope, .name]
        }
    }

    var activeStyles: [OneTapeAppearance.ScreenStyle] {
        allStyles
    }
}

/// Stored identities remain decodable even when retired (`rain`, `trails`) or not yet active.
/// Resolve only at presentation boundaries so saved preferences never break on upgrade.
enum OneTapeScreenAvailability {
    static let selectableStyles: [OneTapeAppearance.ScreenStyle] =
        OneTapeScreenCategory.allCases.flatMap(\.activeStyles)

    static func resolvedStyle(_ stored: OneTapeAppearance.ScreenStyle) -> OneTapeAppearance.ScreenStyle {
        selectableStyles.contains(stored) ? stored : .lcd
    }

    static func nextStyle(after stored: OneTapeAppearance.ScreenStyle) -> OneTapeAppearance.ScreenStyle {
        guard let index = selectableStyles.firstIndex(of: stored) else { return .lcd }
        return selectableStyles[(index + 1) % selectableStyles.count]
    }
}

extension OneTapeAppearance.ScreenStyle {
    var isSelectable: Bool { OneTapeScreenAvailability.selectableStyles.contains(self) }
    var resolvedStyle: Self { OneTapeScreenAvailability.resolvedStyle(self) }
    var isCompanion: Bool { self == .listener || self == .cat }
    var isReflectiveLCD: Bool { self == .lcd || self == .lyrics || isCompanion }
    var requiresStudioPass: Bool { !isReflectiveLCD }
}
