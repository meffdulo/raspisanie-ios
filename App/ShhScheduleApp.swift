import ScheduleCore
import SwiftUI

@main
struct ShhScheduleApp: App {
    var body: some Scene {
        WindowGroup {
            root
        }
    }

    @ViewBuilder private var root: some View {
        #if DEBUG
        if let source = FixtureTransport.source {
            ScheduleScreen(source: source, date: FixtureTransport.date, cache: FixtureTransport.cache)
                .defaultAppStorage(FixtureTransport.defaults)
        } else {
            ScheduleScreen(source: RsreuSource())
        }
        #else
        ScheduleScreen(source: RsreuSource())
        #endif
    }
}

enum ScheduleTheme: String, CaseIterable, Identifiable {
    case shhware = "Shhware"
    case softpaw = "Softpaw"
    case rsreu = "RSREU"

    var id: String { rawValue }
    var isDark: Bool { self == .shhware }
    var background: Color { palette(0x000000, 0xFFFAFD, 0xFFFFFF) }
    var foreground: Color { palette(0xFFFFFF, 0x51345D, 0x243746) }
    var muted: Color { palette(0xA0A0A0, 0x795B86, 0x576F7E) }
    var border: Color { palette(0x333333, 0xE5CFEA, 0xC9DCE9) }
    var selected: Color { palette(0xFFFFFF, 0xEEDAF8, 0x246DA8) }
    var selectedText: Color { palette(0x000000, 0x51345D, 0xFFFFFF) }
    var accent: Color { palette(0xFFFFFF, 0xAD5297, 0x246DA8) }
    var fontDesign: Font.Design { self == .rsreu ? .default : .monospaced }

    func lessonColor(_ type: String) -> Color {
        switch type {
        case "LECTURE": return isDark ? Color(hex: 0x81C784) : Color(hex: 0x28733D)
        case "PRACTICE": return isDark ? Color(hex: 0x64B5F6) : Color(hex: 0x185FA7)
        case "LAB": return isDark ? Color(hex: 0xCE93D8) : Color(hex: 0x7846A1)
        default: return muted
        }
    }

    private func palette(_ dark: UInt32, _ pink: UInt32, _ blue: UInt32) -> Color {
        switch self {
        case .shhware: return Color(hex: dark)
        case .softpaw: return Color(hex: pink)
        case .rsreu: return Color(hex: blue)
        }
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 255) / 255,
                  green: Double((hex >> 8) & 255) / 255,
                  blue: Double(hex & 255) / 255)
    }
}

extension ScheduleMode {
    var russianTitle: String {
        switch self {
        case .group: return "Группы"
        case .lecturer: return "Преподаватели"
        case .classroom: return "Аудитории"
        case .polytech: return "Политех"
        case .custom: return "Своя группа"
        }
    }
}
