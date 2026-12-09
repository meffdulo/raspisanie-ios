import SwiftUI

enum ThemeSurface: String, CaseIterable, Identifiable, Codable {
    case ink = "Чёрный"
    case violet = "Тёмно-фиолетовый"
    case graphite = "Графит"
    case navy = "Ночной синий"

    var id: String { rawValue }
    var color: Color {
        switch self {
        case .ink: return Color(hex: 0x08070A)
        case .violet: return Color(hex: 0x1B102A)
        case .graphite: return Color(hex: 0x1C1F24)
        case .navy: return Color(hex: 0x101D2D)
        }
    }
}

enum ThemeHighlight: String, CaseIterable, Identifiable, Codable {
    case lavender = "Лавандовый"
    case blue = "Голубой"
    case mint = "Мятный"
    case amber = "Янтарный"
    case rose = "Розовый"
    case white = "Белый"

    var id: String { rawValue }
    var color: Color {
        switch self {
        case .lavender: return Color(hex: 0xC7A6FF)
        case .blue: return Color(hex: 0x91CEFF)
        case .mint: return Color(hex: 0x94E3C0)
        case .amber: return Color(hex: 0xFFD58F)
        case .rose: return Color(hex: 0xFFABC8)
        case .white: return Color(hex: 0xF4F4F5)
        }
    }
}

struct ScheduleTheme: Codable, Equatable {
    enum Preset: String, CaseIterable, Identifiable, Codable {
        case shhware = "Shhware"
        case softpaw = "Softpaw"
        case rsreu = "RSREU"
        case custom = "Своя тёмная"

        var id: String { rawValue }
    }

    var preset: Preset = .shhware
    var surface: ThemeSurface = .ink
    var highlight: ThemeHighlight = .lavender

    var isDark: Bool { preset == .shhware || preset == .custom }
    var background: Color { preset == .custom ? surface.color : palette(0x000000, 0xFFFAFD, 0xFFFFFF) }
    var foreground: Color { palette(0xF5F1FA, 0x51345D, 0x243746) }
    var muted: Color { palette(0xB4AEBD, 0x795B86, 0x576F7E) }
    var border: Color { palette(0x41384D, 0xE5CFEA, 0xC9DCE9) }
    var selected: Color { preset == .custom ? highlight.color : palette(0xFFFFFF, 0xEEDAF8, 0x246DA8) }
    var selectedText: Color { palette(0x000000, 0x51345D, 0xFFFFFF) }
    var accent: Color { preset == .custom ? highlight.color : palette(0xFFFFFF, 0xAD5297, 0x246DA8) }
    var fontDesign: Font.Design { preset == .rsreu ? .default : .monospaced }

    func lessonColor(_ type: String) -> Color {
        switch type {
        case "LECTURE": return isDark ? Color(hex: 0x81C784) : Color(hex: 0x28733D)
        case "PRACTICE": return isDark ? Color(hex: 0x64B5F6) : Color(hex: 0x185FA7)
        case "LAB": return isDark ? Color(hex: 0xCE93D8) : Color(hex: 0x7846A1)
        default: return muted
        }
    }

    private func palette(_ dark: UInt32, _ pink: UInt32, _ blue: UInt32) -> Color {
        switch preset {
        case .shhware, .custom: return Color(hex: dark)
        case .softpaw: return Color(hex: pink)
        case .rsreu: return Color(hex: blue)
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 255) / 255,
                  green: Double((hex >> 8) & 255) / 255,
                  blue: Double(hex & 255) / 255)
    }
}
