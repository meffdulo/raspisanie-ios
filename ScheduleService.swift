import Foundation
import SwiftSoup

actor ScheduleService {
    static let shared = ScheduleService()
    private nonisolated let baseURL = "https://rasp.rsreu.ru/schedule-frame/group"
    private let universityZone = TimeZone(identifier: "Europe/Moscow")!
    private let session = URLSession.shared
    private init() {}
    
    static let dateFormatter: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Europe/Moscow"); return f
    }()
    static let timeFormatter: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; f.timeZone = TimeZone(identifier: "Europe/Moscow"); return f
    }()
    static func monday(_ date: Date) -> Date {
        var cal = Calendar(identifier: .iso8601); cal.timeZone = TimeZone(identifier: "Europe/Moscow")!
        var comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        comps.weekday = 2
        return cal.date(from: comps) ?? date
    }
    static func moscowTime() -> Date { timeFormatter.date(from: timeFormatter.string(from: Date())) ?? Date() }
    
    // MARK: - Public API
    
    func refreshSchedule(for settings: Settings, week: Date = ScheduleService.monday(Date())) async throws -> Snapshot {
        let weekString = Self.dateFormatter.string(from: week)
        let cacheKey = cacheKey(for: settings, week: week)
        let parsed: ParsedWeek
        if settings.isSheets { parsed = try await parseSheet(group: settings.group, week: week) }
        else {
            let groupId = try await findGroupId(faculty: settings.faculty, group: settings.group)
            parsed = try await parseSchedule(faculty: settings.faculty, groupId: groupId, week: week)
        }
        let snapshot = Snapshot(
            title: "\(settings.group) / \(formattedWeek(week))",
            lessons: parsed.days.flatMap { $0 },
            status: "SYNCED \(formattedUpdated()) MSK",
            parity: parsed.parity
        )
        await CacheService.shared.save(snapshot, forKey: cacheKey)
        await CacheService.shared.removeError(forKey: cacheKey)
        return snapshot
    }
    
    @MainActor func loadCachedSnapshot(for settings: Settings, week: Date = ScheduleService.monday(Date())) -> Snapshot? {
        CacheService.shared.loadSnapshot(forKey: cacheKey(for: settings, week: week))
    }
    @MainActor func loadCachedError(for settings: Settings, week: Date = ScheduleService.monday(Date())) -> String? {
        CacheService.shared.loadError(forKey: cacheKey(for: settings, week: week))
    }
    
    // MARK: - Browse Mode API
    
    func loadBrowseCatalog(mode: BrowseMode, filters: [String: String]) async throws -> BrowseCatalog {
        let url = browseCatalogURL(mode: mode, filters: filters)
        let doc = try await fetchDocument(url)
        return try parseBrowseCatalog(doc, mode: mode)
    }
    
    func refreshBrowseWeek(target: BrowseTarget, date: Date) async throws -> Snapshot {
        let week = ScheduleService.monday(date)
        let weekString = Self.dateFormatter.string(from: week)
        let url = "\(baseURL)?faculty=\(target.filters["faculty"] ?? "")&group=\(target.option.value)&date=\(weekString)"
        let doc = try await fetchDocument(url)
        let parsed = try parseWeekTable(doc, week: week)
        let lessons = parsed.days.flatMap { $0 }
        return Snapshot(
            title: "\(target.option.label) / \(formattedWeek(week))",
            lessons: lessons,
            status: "SYNCED \(formattedUpdated()) MSK",
            parity: parsed.parity
        )
    }
    
    // MARK: - Core Parsing
    
    private func findGroupId(faculty: Int, group: String) async throws -> Int {
        let doc = try await fetchDocument("\(baseURL)?faculty=\(faculty)")
        guard let field = try doc.selectFirst("div[name=group]"),
              let optionsJson = try? field.attr(":options"),
              let optionsData = optionsJson.data(using: .utf8),
              let options = try? JSONSerialization.jsonObject(with: optionsData) as? [[String: Any]] else {
            throw ScheduleError.groupListNotFound
        }
        let matches = options.compactMap { opt -> Int? in
            guard let id = opt["value"] as? Int,
                  let label = opt["label"] as? String,
                  id > 0,
                  label.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(group) == .orderedSame else { return nil }
            return id
        }
        guard matches.count == 1 else { throw matches.isEmpty ? ScheduleError.groupNotFound(group) : ScheduleError.multipleGroupsFound(group) }
        return matches[0]
    }
    
    private func parseSchedule(faculty: Int, groupId: Int, week: Date) async throws -> ParsedWeek {
        let weekString = Self.dateFormatter.string(from: week)
        let doc = try await fetchDocument("\(baseURL)?faculty=\(faculty)&group=\(groupId)&date=\(weekString)")
        guard let selectedGroup = try doc.selectFirst("div[name=group]")?.attr(":value"), Int(selectedGroup) == groupId,
              let selectedFaculty = try doc.selectFirst("select[name=faculty] option[selected]")?.attr("value"), Int(selectedFaculty) == faculty,
              let selectedWeek = try doc.selectFirst("select[name=date] option[selected]")?.attr("value"), selectedWeek == weekString else {
            throw ScheduleError.invalidResponse
        }
        return try parseWeekTable(doc, week: week)
    }
    
    private func parseWeekTable(_ doc: Document, week: Date) throws -> ParsedWeek {
        guard let table = try doc.selectFirst("table.table-vertical-borders") else { throw ScheduleError.noTimetable }
        let rows = try table.select("tr").array()
        let headers = rows.first?.children().array().filter { $0.tagName() == "th" } ?? []
        guard headers.count >= 7 && headers.count <= 8, try headers.first()?.text() == "Время" else { throw ScheduleError.unexpectedFormat }
        let dayCount = headers.count - 1
        let weekdays = ["Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье"]
        let dateFmt = DateFormatter(); dateFmt.timeZone = universityZone; dateFmt.locale = Locale(identifier: "ru_RU"); dateFmt.dateFormat = "d MMMM"
        for day in 0..<dayCount {
            let header = headers[day + 1]
            let expectedDate = dateFmt.string(from: Calendar.current.date(byAdding: .day, value: day, to: week)!)
            if try (header.ownText() != weekdays[day] || header.selectFirst("span")?.text() != expectedDate) { throw ScheduleError.unexpectedDates }
        }
        var days: [[Lesson]] = Array(repeating: [], count: 7)
        for row in rows.dropFirst() {
            let cells = row.children().array().filter { $0.tagName() == "td" }
            guard cells.count == dayCount + 1, !cells.contains(where: { $0.hasAttr("colspan") || $0.hasAttr("rowspan") }) else { throw ScheduleError.unexpectedRow }
            let timeCells = try cells.first?.children().array().map { try $0.text() } ?? []
            guard timeCells.count == 2, timeCells.allSatisfy({ $0.range(of: #"^\d{2}:\d{2}$"#, options: .regularExpression) != nil }),
                  let start = Self.timeFormatter.date(from: timeCells[0]), let end = Self.timeFormatter.date(from: timeCells[1]), end > start else { throw ScheduleError.invalidTime }
            let timeString = "\(timeCells[0])–\(timeCells[1])"
            for day in 0..<dayCount {
                let cell = cells[day + 1]
                guard !(try cell.text()).isEmpty else { continue }
                let lessons = cell.children().array().filter { $0.tagName() == "div" }
                guard !lessons.isEmpty else { throw ScheduleError.invalidCell }
                let parsedLessons = try lessons.map { try parseLesson($0, browsing: false) }
                let grouped = Dictionary(grouping: parsedLessons) { LessonKey(title: $0.title, type: $0.type) }
                for (key, parts) in grouped.sorted(by: { $0.key.title < $1.key.title }) {
                    let rooms = combinedDetails(parts) { $0.room }
                    let teachers = combinedDetails(parts) { $0.teacher }
                    let groups = combinedDetails(parts) { $0.groups }
                    days[day].append(Lesson(day: day, time: timeString, title: key.title, type: key.type, rooms: rooms, teachers: teachers, note: "", groups: groups))
                }
            }
        }
        let weekLabel = try doc.selectFirst("select[name=date] option[selected]")?.text() ?? ""
        let parity = weekLabel.contains("числ.") ? "NUMERATOR" : (weekLabel.contains("знам.") ? "DENOMINATOR" : "")
        return ParsedWeek(parity: parity, days: days)
    }
    
    // MARK: - Browse Catalog Parsing
    
    private func browseCatalogURL(mode: BrowseMode, filters: [String: String]) -> String {
        var comps = URLComponents(string: baseURL)!
        var items: [URLQueryItem] = []
        if let faculty = filters["faculty"] { items.append(URLQueryItem(name: "faculty", value: faculty)) }
        if let department = filters["department"] { items.append(URLQueryItem(name: "department", value: department)) }
        if let building = filters["building"] { items.append(URLQueryItem(name: "building", value: building)) }
        comps.queryItems = items
        return comps.url!.absoluteString
    }
    
    private func parseBrowseCatalog(_ doc: Document, mode: BrowseMode) throws -> BrowseCatalog {
        // Filters: faculty, department, building (depends on mode)
        var filters: [BrowseFilter] = []
        let filterNames = mode == .group ? ["faculty", "department"] : (mode == .teacher ? ["faculty", "department"] : ["building"])
        for fname in filterNames {
            guard let select = try doc.selectFirst("select[name=\(fname)]") else { continue }
            let options = try select.select("option").array().compactMap { opt -> BrowseOption? in
                let val = try opt.attr("value")
                let label = try opt.text().trimmingCharacters(in: .whitespacesAndNewlines)
                guard !val.isEmpty, val != "0" else { return nil }
                return BrowseOption(value: val, label: label)
            }
            if !options.isEmpty {
                let labelMap = ["faculty": "Факультет", "department": "Кафедра", "building": "Корпус"]
                filters.append(BrowseFilter(name: fname, label: labelMap[fname] ?? fname, options: options))
            }
        }
        // Targets: groups/teachers/rooms
        guard let targetSelect = try doc.selectFirst("div[name=group]"), // reused for all modes
              let optionsJson = try? targetSelect.attr(":options"),
              let optionsData = optionsJson.data(using: .utf8),
              let options = try? JSONSerialization.jsonObject(with: optionsData) as? [[String: Any]] else {
            throw ScheduleError.groupListNotFound
        }
        let targets = options.compactMap { opt -> BrowseOption? in
            guard let val = opt["value"] as? Int, val > 0,
                  let label = opt["label"] as? String else { return nil }
            return BrowseOption(value: String(val), label: label.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return BrowseCatalog(filters: filters, targets: targets)
    }
    
    // MARK: - Shared Helpers
    
    private func parseLesson(_ element: Element, browsing: Bool) throws -> LessonPart {
        let type: String
        if let badge = try element.selectFirst(".schedule-lesson-type-badge")?.text() {
            switch badge { case "Лек.": type = "LECTURE"; case "Лаб.": type = "LAB"; case "Упр.": type = "PRACTICE"; default: type = badge }
        } else { type = "" }
        let teacher = try element.select("a[href*=lecturer=]").array().map { normalize(try $0.text()) }.joined(separator: ", ")
        let room = try element.select("a[href*=classroom=]").array().map { normalize(try $0.text()) }.joined(separator: ", ")
        let distance = try element.selectFirst(".badge-distance") != nil ? "REMOTE" : ""
        let groups = try element.select("a[href*=group=]").array().map { normalize(try $0.text()) }.uniqued().joined(separator: ", ")
        var rawTitle = normalize(try element.ownText()).replacingOccurrences(of: "ауд.", with: "").trimmingCharacters(in: .whitespacesAndNewlines.union(.init(charactersIn: ",")))
        if browsing {
            rawTitle = rawTitle.replacingOccurrences(of: #"(?:[,;]\s*)?(?:ауд\.|гр\.|группы?:)\s*$"#, with: "", options: [.regularExpression, .caseInsensitive]).trimmingCharacters(in: .whitespacesAndNewlines.union(.init(charactersIn: ",")))
        }
        let subgroupPattern = #",?\s*п\.г\.\s*(\d+)\s*$"#
        let subgroup = rawTitle.range(of: subgroupPattern, options: .regularExpression).flatMap { match in String(rawTitle[match]).trimmingCharacters(in: .init(charactersIn: ",.пгп ")).components(separatedBy: " ").last } ?? ""
        let cleanTitle = rawTitle.replacingOccurrences(of: subgroupPattern, with: "", options: .regularExpression)
        let parts = cleanTitle.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let title = parts.uniqued().joined(separator: ", ")
        guard !title.isEmpty else { throw ScheduleError.missingSubject }
        let combinedRoom = [room, distance].filter { !$0.isEmpty }.joined(separator: " / ")
        return LessonPart(title: title, type: type, room: combinedRoom, teacher: teacher, subgroup: subgroup, groups: groups)
    }
    
    private func fetchDocument(_ urlString: String) async throws -> Document {
        guard let url = URL(string: urlString) else { throw ScheduleError.invalidURL }
        var request = URLRequest(url: url)
        request.setValue("shh-schedule/0.5 (personal schedule client)", forHTTPHeaderField: "User-Agent")
        request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 15
        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else { throw ScheduleError.networkError }
        if httpResponse.statusCode != 200 { throw ScheduleError.httpError(httpResponse.statusCode) }
        guard let html = String(data: data, encoding: .utf8) else { throw ScheduleError.encodingError }
        return try SwiftSoup.parse(html)
    }
    
    private func normalize(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private func combinedDetails(_ parts: [LessonPart], _ value: (LessonPart) -> String) -> String {
        let filtered = parts.filter { !value($0).isEmpty }
        let grouped = Dictionary(grouping: filtered, by: value)
        return grouped.map { (label, items) in
            let subgroups = items.compactMap { $0.subgroup }.uniqued()
            if grouped.count > 1 && !subgroups.isEmpty { return "\(label) (\(subgroups.joined(separator: ",")))" }
            return label
        }.joined(separator: " / ")
    }
    
    private nonisolated func cacheKey(for settings: Settings, week: Date) -> String {
        let prefix = settings.isSheets ? "v4:sheets" : "v3:\(settings.faculty)"
        return "\(prefix):\(settings.group):\(Self.dateFormatter.string(from: week))"
    }
    
    private func formattedWeek(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = Locale.current; f.dateFormat = "EEE, dd MMM"; f.timeZone = universityZone; return f.string(from: date).uppercased()
    }
    private func formattedUpdated() -> String {
        let f = DateFormatter(); f.dateFormat = "dd.MM HH:mm"; f.timeZone = universityZone; return f.string(from: Date())
    }
    private func parseSheet(group: String, week: Date) async throws -> ParsedWeek { throw ScheduleError.notImplemented }
    
    nonisolated func officialURL(for settings: Settings, date: Date = Date()) -> String {
        if settings.isSheets { return "https://docs.google.com/spreadsheets/d/1BxiMVs0XRA5nFMdKvBdBZjgmUUqptlbs74OgvE2upms" }
        let cacheKey = cacheKey(for: settings, week: Self.monday(date))
        let groupId = UserDefaults.standard.string(forKey: cacheKey)
            .flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }
            .flatMap { $0["group_id"] as? Int } ?? 0
        return groupId > 0 ? "\(baseURL)?faculty=\(settings.faculty)&group=\(groupId)&date=\(Self.dateFormatter.string(from: Self.monday(date)))" : "\(baseURL)?faculty=\(settings.faculty)"
    }
}

private struct LessonKey: Hashable { let title, type: String }
private struct LessonPart { let title, type, room, teacher, subgroup, groups: String }
private struct ParsedWeek { let parity: String; let days: [[Lesson]] }

enum ScheduleError: LocalizedError {
    case groupListNotFound, groupNotFound(String), multipleGroupsFound(String), invalidResponse
    case noTimetable, unexpectedFormat, unexpectedDates, unexpectedRow, invalidTime
    case invalidCell, missingSubject, invalidURL, networkError, httpError(Int), encodingError, notImplemented
    var errorDescription: String? {
        switch self {
        case .groupListNotFound: return "Group list not found"
        case .groupNotFound(let g): return "Group \(g) not found"
        case .multipleGroupsFound(let g): return "Multiple groups match \(g)"
        case .invalidResponse: return "Site returned a different group, faculty or week"
        case .noTimetable: return "No timetable published for this week"
        case .unexpectedFormat: return "Unexpected timetable format"
        case .unexpectedDates: return "Unexpected timetable dates"
        case .unexpectedRow: return "Unexpected timetable row"
        case .invalidTime: return "Invalid class time"
        case .invalidCell: return "Invalid class cell"
        case .missingSubject: return "Missing subject name"
        case .invalidURL: return "Invalid URL"
        case .networkError: return "Network error"
        case .httpError(let code): return "HTTP \(code)"
        case .encodingError: return "Encoding error"
        case .notImplemented: return "Not implemented"
        }
    }
}

extension Array where Element: Hashable { func uniqued() -> [Element] { var seen = Set<Element>(); return filter { seen.insert($0).inserted } } }
