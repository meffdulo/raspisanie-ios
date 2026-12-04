import Foundation

struct Lesson: Codable, Equatable, Identifiable {
    var id = UUID()
    var day: Int = 0
    let time: String
    let title: String
    let type: String
    let rooms: String
    let teachers: String
    let note: String
    var groups: String = ""
    
    var isEmpty: Bool { title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var displayType: String {
        switch type {
        case "LECTURE": return "лекция"
        case "LAB": return "лаб."
        case "PRACTICE": return "практика"
        default: return type
        }
    }
    var timeInterval: (start: String, end: String)? {
        let parts = time.split(separator: "–")
        guard parts.count == 2 else { return nil }
        return (String(parts[0]), String(parts[1]))
    }
}

struct Snapshot: Codable, Equatable {
    let title: String
    let lessons: [Lesson]?
    let status: String
    let parity: String
    var hasData: Bool { lessons != nil && !lessons!.isEmpty }
    var isError: Bool { lessons == nil }
}

enum BrowseMode: String, CaseIterable, Identifiable {
    case group = "GROUP", teacher = "TEACHER", room = "ROOM"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .group: return "группы"
        case .teacher: return "преподаватели"
        case .room: return "аудитории"
        }
    }
    var englishLabel: String {
        switch self {
        case .group: return "groups"
        case .teacher: return "teachers"
        case .room: return "rooms"
        }
    }
}

struct BrowseOption: Equatable, Identifiable {
    let id = UUID()
    let value: String
    let label: String
}

struct BrowseFilter: Identifiable { var id: String { name }; let name: String; let label: String; let options: [BrowseOption] }
struct BrowseCatalog { let filters: [BrowseFilter]; let targets: [BrowseOption] }
struct BrowseTarget: Equatable { let mode: BrowseMode; let option: BrowseOption; let filters: [String: String] }

struct BrowseState {
    var catalog: BrowseCatalog?
    var target: BrowseTarget?
    var filters: [String: String] = [:]
    var loading = false
    var error: String = ""
}
