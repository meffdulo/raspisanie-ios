import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct CustomScheduleSource: ScheduleSource {
    private static let session = URLSession(configuration: .ephemeral, delegate: NoRedirect(), delegateQueue: nil)

    public init() {}

    public func catalog(mode: ScheduleMode, filters: [String: String]) async throws -> ScheduleCatalog {
        throw ScheduleError.invalidTemplate
    }

    public func url(for selection: ScheduleSelection, monday: Date) -> URL? {
        guard selection.mode == .custom, let template = selection.filters["template"] else { return nil }
        return Self.url(template: template, group: selection.option.label, monday: monday)
    }

    public static func url(template: String, group: String, monday: Date) -> URL? {
        let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        guard template.utf8.count <= 2048, template.contains("{group}"), template.contains("{week}"),
              !group.isEmpty, let encoded = group.addingPercentEncoding(withAllowedCharacters: unreserved) else {
            return nil
        }
        let raw = template.replacingOccurrences(of: "{group}", with: encoded)
            .replacingOccurrences(of: "{week}", with: UniversityCalendar.format(monday, as: "yyyy-MM-dd"))
        guard let components = URLComponents(string: raw), components.scheme == "https",
              let host = components.host, !host.isEmpty, components.user == nil,
              components.password == nil, components.fragment == nil else { return nil }
        return components.url
    }

    public func week(for selection: ScheduleSelection, monday: Date) async throws -> ScheduleWeek {
        guard let url = url(for: selection, monday: monday) else { throw ScheduleError.invalidTemplate }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await Self.session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw ScheduleError.invalidResponse }
        guard response.statusCode == 200 else { throw ScheduleError.httpStatus(response.statusCode) }
        guard data.count <= 1_048_576 else { throw ScheduleError.invalidResponse }
        return try Self.parse(data, group: selection.option.label, monday: monday)
    }

    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    private struct Payload: Decodable {
        let version: Int
        let group: String
        let week: String
        let parity: String?
        let days: [[Row]]
        let bell_times: [[String]]?
    }

    private struct Row: Decodable {
        let time: String
        let title: String
        let type: String?
        let rooms: String?
        let teachers: String?
        let note: String?
    }

    static func parse(_ data: Data, group: String, monday: Date) throws -> ScheduleWeek {
        let payload = try JSONDecoder().decode(Payload.self, from: data)
        guard payload.version == 1, payload.group == group,
              payload.week == UniversityCalendar.format(monday, as: "yyyy-MM-dd") else {
            throw ScheduleError.mismatchedSelection
        }
        let parity = payload.parity ?? ""
        guard ["", "NUMERATOR", "DENOMINATOR"].contains(parity),
              payload.days.count == 7, payload.days.allSatisfy({ $0.count <= 100 }) else {
            throw ScheduleError.unexpectedFormat
        }
        let bells = payload.bell_times?.map { $0.map(normalizedTime) }
        if let bells {
            guard bells.count == 7, bells.allSatisfy({ $0.count <= 99 }),
                  bells.joined().allSatisfy({ LessonTime($0) != nil }) else {
                throw ScheduleError.unexpectedFormat
            }
        }
        let days = try payload.days.map { day in
            try day.map { row in
                let time = normalizedTime(row.time)
                let other = [row.type ?? "", row.rooms ?? "", row.teachers ?? "", row.note ?? ""]
                guard !row.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      LessonTime(time) != nil, ([row.title] + other).allSatisfy({ $0.count <= 1000 }) else {
                    throw ScheduleError.malformedLesson
                }
                return Lesson(id: UUID(), time: time, title: row.title, type: other[0], rooms: other[1],
                              teachers: other[2], groups: "", teacherLinks: [], roomLinks: [], note: row.note)
            }.sorted { $0.time < $1.time }
        }
        return ScheduleWeek(days: days, bellTimes: [], parity: parity, dayBellTimes: bells)
    }

    private static func normalizedTime(_ time: String) -> String {
        time.replacingOccurrences(of: "-", with: "–")
    }
}
