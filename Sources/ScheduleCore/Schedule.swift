import Foundation

public enum UniversityCalendar {
    public static let calendar: Calendar = {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(identifier: "Europe/Moscow")!
        return calendar
    }()

    public static func monday(containing date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)!.start
    }

    public static func addDays(_ days: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: days, to: date)!
    }

    public static func dayIndex(_ date: Date) -> Int {
        (calendar.component(.weekday, from: date) + 5) % 7
    }

    public static func format(_ date: Date, as format: String, locale: String = "en_US_POSIX") -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: locale)
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }
}

public enum ScheduleMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case group, lecturer, classroom, polytech, custom
    public var id: String { rawValue }
}

public struct ScheduleOption: Codable, Hashable, Identifiable, Sendable {
    public let value: String
    public let label: String
    public var id: String { value }

    public init(value: String, label: String) {
        self.value = value
        self.label = label
    }
}

public struct ScheduleFilter: Identifiable, Sendable {
    public let id: String
    public let label: String
    public let options: [ScheduleOption]
}

public struct ScheduleCatalog: Sendable {
    public let filters: [ScheduleFilter]
    public let options: [ScheduleOption]
}

public struct ScheduleSelection: Codable, Hashable, Sendable {
    public let mode: ScheduleMode
    public let filters: [String: String]
    public let option: ScheduleOption

    public init(mode: ScheduleMode, filters: [String: String], option: ScheduleOption) {
        self.mode = mode
        self.filters = filters
        self.option = option
    }
}

public struct Lesson: Codable, Identifiable, Sendable {
    public let id: UUID
    public let time: String
    public let title: String
    public let type: String
    public let rooms: String
    public let teachers: String
    public let groups: String
    public let teacherLinks: [ScheduleOption]
    public let roomLinks: [ScheduleOption]
    public var note: String? = nil
}

public struct ScheduleWeek: Codable, Sendable {
    public let days: [[Lesson]]
    public let bellTimes: [String]
    public let parity: String
    var dayBellTimes: [[String]]? = nil

    public func bellTimes(for day: Int) -> [String] {
        dayBellTimes?[day] ?? bellTimes
    }
}

public enum ScheduleError: LocalizedError, Equatable {
    case invalidResponse, noTimetable, weekNotInWorkbook, unexpectedFormat, mismatchedSelection, malformedLesson, invalidTemplate
    case httpStatus(Int)

    public static func displayMessage(for error: Error) -> String {
        if let sourceError = error as? ScheduleError {
            return sourceError.localizedDescription
        }
        if let network = error as? URLError {
            switch network.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
                return "Нет подключения к интернету. Проверьте сеть и обновите расписание."
            case .timedOut:
                return "Сервер расписания не ответил вовремя. Попробуйте ещё раз."
            case .dnsLookupFailed, .cannotFindHost:
                return "Не удалось найти сервер расписания. Проверьте подключение или адрес источника."
            case .cannotConnectToHost:
                return "Не удалось подключиться к серверу расписания. Попробуйте позже."
            default: break
            }
        }
        return "Не удалось загрузить расписание. Попробуйте ещё раз."
    }

    public var errorDescription: String? {
        switch self {
        case .invalidResponse: return "Сервер расписания вернул ошибку."
        case .noTimetable: return "Расписание на эту неделю не опубликовано."
        case .weekNotInWorkbook: return "Этой недели нет в таблице расписания Политеха."
        case .httpStatus(let code): return "Сервер расписания вернул ошибку HTTP \(code)."
        case .unexpectedFormat: return "Формат расписания изменился."
        case .mismatchedSelection: return "Сайт вернул расписание для другого запроса."
        case .invalidTemplate: return "Укажите адрес HTTPS с параметрами {group} и {week}."
        case .malformedLesson: return "На сайте обнаружена неполная запись о занятии."
        }
    }
}

public protocol ScheduleSource: Sendable {
    func catalog(mode: ScheduleMode, filters: [String: String]) async throws -> ScheduleCatalog
    func week(for selection: ScheduleSelection, monday: Date) async throws -> ScheduleWeek
    func url(for selection: ScheduleSelection, monday: Date) -> URL?
}
