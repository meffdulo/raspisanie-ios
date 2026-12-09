import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import SwiftSoup

public struct RsreuSource: ScheduleSource {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func catalog(mode: ScheduleMode, filters: [String: String]) async throws -> ScheduleCatalog {
        guard mode != .custom, mode != .polytech else { throw ScheduleError.invalidTemplate }
        let html = try await download(endpoint(mode: mode, parameters: filters))
        return try RsreuParser.catalog(html, mode: mode)
    }

    public func week(for selection: ScheduleSelection, monday: Date) async throws -> ScheduleWeek {
        guard let url = url(for: selection, monday: monday) else { throw ScheduleError.invalidTemplate }
        let html = try await download(url)
        return try RsreuParser.week(html, selection: selection, monday: monday)
    }

    public func url(for selection: ScheduleSelection, monday: Date) -> URL? {
        guard selection.mode != .custom, selection.mode != .polytech else { return nil }
        var parameters = selection.filters
        parameters[selection.mode.rawValue] = selection.option.value
        parameters["date"] = UniversityCalendar.format(monday, as: "yyyy-MM-dd")
        return endpoint(mode: selection.mode, parameters: parameters)
    }

    private func endpoint(mode: ScheduleMode, parameters: [String: String]) -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "rasp.rsreu.ru"
        components.path = "/schedule-frame/\(mode.rawValue)"
        if !parameters.isEmpty {
            components.queryItems = parameters.keys.sorted().map { URLQueryItem(name: $0, value: parameters[$0]) }
        }
        return components.url!
    }

    private func download(_ url: URL) async throws -> String {
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        request.setValue("ShhSchedule-iOS/1.0", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse,
              response.url?.host == url.host,
              response.url?.scheme == "https" else { throw ScheduleError.invalidResponse }
        guard response.statusCode == 200 else { throw ScheduleError.httpStatus(response.statusCode) }
        guard data.count <= 2 * 1_024 * 1_024,
              let html = String(data: data, encoding: .utf8) else {
            throw ScheduleError.invalidResponse
        }
        return html
    }
}
