import SwiftUI

enum ScheduleTheme: String, CaseIterable, Identifiable {
    case shhware = "SHHWARE"
    case vikusya = "VIKUSYA"
    
    var id: String { rawValue }
    
    var label: String {
        switch self {
        case .shhware: return "Shhware"
        case .vikusya: return "Softpaw"
        }
    }
    
    var background: Color {
        switch self {
        case .shhware: return Color(hex: "000000")
        case .vikusya: return Color(hex: "FFFDFD")
        }
    }
    var surface: Color {
        switch self {
        case .shhware: return Color(hex: "000000")
        case .vikusya: return Color.white
        }
    }
    var primary: Color {
        switch self {
        case .shhware: return Color.white
        case .vikusya: return Color(hex: "51345D")
        }
    }
    var muted: Color {
        switch self {
        case .shhware: return Color(hex: "A0A0A0")
        case .vikusya: return Color(hex: "795B86")
        }
    }
    var border: Color {
        switch self {
        case .shhware: return Color(hex: "333333")
        case .vikusya: return Color(hex: "E5CFEA")
        }
    }
    var selected: Color {
        switch self {
        case .shhware: return Color.white
        case .vikusya: return Color(hex: "EEDAF8")
        }
    }
    var onSelected: Color {
        switch self {
        case .shhware: return Color.black
        case .vikusya: return Color(hex: "51345D")
        }
    }
    var accent: Color {
        switch self {
        case .shhware: return Color.white
        case .vikusya: return Color(hex: "AD5297")
        }
    }
    var statusBarStyle: ColorScheme {
        switch self {
        case .shhware: return .dark
        case .vikusya: return .light
        }
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default: (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(.sRGB, red: Double(r)/255, green: Double(g)/255, blue: Double(b)/255, opacity: Double(a)/255)
    }
}
