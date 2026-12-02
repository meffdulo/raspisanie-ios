import Foundation
import SwiftUI

struct Settings: Codable, Equatable {
    var group: String = "620"
    var faculty: Int = 2
    var university: String = "rsreu"
    
    static let faculties: [(Int, String)] = [
        (1, "ФРТ"), (2, "ФЭ"), (3, "ФАИТУ"),
        (4, "ФВТ"), (5, "ИЭФ"), (10, "ОА"), (11, "ИДО")
    ]
    
    var facultyAbbreviation: String {
        Self.faculties.first { $0.0 == faculty }?.1 ?? "ФЭ"
    }
    var isSheets: Bool { university == "sheets" }
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case english = "en"
    case russian = "ru"
    var id: String { rawValue }
    var label: String { self == .english ? "English" : "Русский" }
    var locale: Locale { self == .english ? Locale(identifier: "en_US") : Locale(identifier: "ru_RU") }
}

enum AppFont: String, CaseIterable, Identifiable {
    case system = "System Mono"
    case jetbrains = "JetBrains Mono"
    case unifont = "GNU Unifont"
    case firaCode = "Fira Code"
    var id: String { rawValue }
    var label: String { rawValue }
    var fontName: String? {
        switch self {
        case .system: return nil
        case .jetbrains: return "JetBrainsMono-Regular"
        case .unifont: return "Unifont"
        case .firaCode: return "FiraCode-Regular"
        }
    }
    func font(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if let fontName = fontName { return Font.custom(fontName, size: size).weight(weight) }
        return Font.system(size: size, weight: weight, design: .monospaced)
    }
}

enum StorageKeys: String {
    case group = "group", faculty = "faculty", university = "university"
    case showTeachers = "show_teachers", language = "language"
    case theme = "interface_theme", font = "interface_font"
    case lastCacheCleanup = "last_cache_cleanup"
}
