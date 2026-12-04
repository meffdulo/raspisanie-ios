import Foundation
import SwiftSoup

enum RsreuParser {
    static func catalog(_ html: String, mode: ScheduleMode) throws -> ScheduleCatalog {
        let document = try SwiftSoup.parse(html)
        guard let form = try document.firstMatching("form#schedule-form") else { throw ScheduleError.unexpectedFormat }
        var filters: [ScheduleFilter] = []
        for field in try form.select("select[name], div[name]").array() {
            let name = try field.attr("name")
            guard name != "date" else { continue }
            let options: [ScheduleOption]
            if field.hasAttr(":options") {
                let json = Data(try field.attr(":options").utf8)
                guard let entries = try JSONSerialization.jsonObject(with: json) as? [[String: Any]] else {
                    throw ScheduleError.unexpectedFormat
                }
                options = entries.compactMap { entry in
                    let value = entry["value"] as? String ?? (entry["value"] as? Int).map { String($0) }
                    guard let value, let label = entry["label"] as? String else { return nil }
                    return ScheduleOption(value: value, label: label.trimmingCharacters(in: .whitespacesAndNewlines))
                }
            } else if field.tagName() == "select" {
                options = try field.select("option").array().map {
                    ScheduleOption(value: try $0.attr("value"), label: try $0.text())
                }
            } else {
                continue
            }
            var seen = Set<String>()
            let valid = options.filter {
                !["", "0", "null"].contains($0.value) && !$0.label.isEmpty && seen.insert($0.value).inserted
            }
            if name == mode.rawValue { return ScheduleCatalog(filters: filters, options: valid) }
            let label = try field.parent()?.parent()?.firstMatching(".label")?.text() ?? name
            filters.append(ScheduleFilter(id: name, label: label, options: valid))
        }
        throw ScheduleError.unexpectedFormat
    }

    static func week(_ html: String, selection: ScheduleSelection, monday: Date) throws -> ScheduleWeek {
        let document = try SwiftSoup.parse(html)
        let date = try document.firstMatching("select[name=date] option[selected]")
        let name = selection.mode.rawValue
        let selected = try document.firstMatching("div[name=\(name)]")?.attr(":value")
            ?? document.firstMatching("select[name=\(name)] option[selected]")?.attr("value")
        guard selected == selection.option.value,
              try date?.attr("value") == UniversityCalendar.format(monday, as: "yyyy-MM-dd") else {
            throw ScheduleError.mismatchedSelection
        }
        if selection.mode == .group, let faculty = selection.filters["faculty"] {
            guard try document.firstMatching("select[name=faculty] option[selected]")?.attr("value") == faculty else {
                throw ScheduleError.mismatchedSelection
            }
        }
        guard let table = try document.firstMatching("table.table-vertical-borders") else {
            throw ScheduleError.noTimetable
        }
        let rows = try table.select("tr").array()
        let headers = rows.first?.children().array().filter { $0.tagName() == "th" } ?? []
        guard (7...8).contains(headers.count), try headers.first?.text() == "Время" else {
            throw ScheduleError.unexpectedFormat
        }
        for (index, header) in headers.dropFirst().enumerated() {
            let day = UniversityCalendar.addDays(index, to: monday)
            guard header.ownText() == UniversityCalendar.format(day, as: "EEEE", locale: "ru_RU").capitalized,
                  try header.firstMatching("span")?.text() == UniversityCalendar.format(day, as: "d MMMM", locale: "ru_RU") else {
                throw ScheduleError.unexpectedFormat
            }
        }

        var days = Array(repeating: [Lesson](), count: 7)
        var bells: [String] = []
        for row in rows.dropFirst() {
            let cells = row.children().array()
            guard cells.count == headers.count, cells.allSatisfy({
                $0.tagName() == "td" && !$0.hasAttr("rowspan") && !$0.hasAttr("colspan")
            }) else { throw ScheduleError.unexpectedFormat }
            let times = try cells[0].children().array().map { try $0.text() }
            guard times.count == 2,
                  times.allSatisfy({ $0.range(of: #"^(?:[01][0-9]|2[0-3]):[0-5][0-9]$"#, options: .regularExpression) != nil }),
                  times[0] < times[1] else { throw ScheduleError.unexpectedFormat }
            let time = times.joined(separator: "–")
            bells.append(time)
            for (day, cell) in cells.dropFirst().enumerated() where try !cell.text().isEmpty {
                days[day].append(contentsOf: try parseCell(cell, time: time, browsing: selection.mode != .group))
            }
        }
        let label = try date?.text() ?? ""
        let parity = label.contains("числ.") ? "NUMERATOR" : label.contains("знам.") ? "DENOMINATOR" : ""
        return ScheduleWeek(days: days, bellTimes: bells, parity: parity)
    }

    private struct Subject: Hashable {
        let title: String
        let type: String
        let remote: Bool
    }

    private struct Part {
        let subject: Subject
        let subsection: String
        let room: String
        let teacher: String
        let groups: String
        let teacherLinks: [ScheduleOption]
        let roomLinks: [ScheduleOption]
    }

    private static func parseCell(_ cell: Element, time: String, browsing: Bool) throws -> [Lesson] {
        let entries = cell.children().array().filter { $0.tagName() == "div" }
        guard !entries.isEmpty else { throw ScheduleError.malformedLesson }
        let parts = try entries.map { try parsePart($0, browsing: browsing) }
        let grouped = Dictionary(grouping: parts, by: \.subject)
        return unique(parts.map(\.subject)).map { subject in
            let items = grouped[subject] ?? []
            return Lesson(id: UUID(), time: time, title: subject.title, type: subject.type,
                          rooms: details(items, \.room), teachers: details(items, \.teacher),
                          groups: details(items, \.groups),
                          teacherLinks: unique(items.flatMap(\.teacherLinks)), roomLinks: unique(items.flatMap(\.roomLinks)))
        }
    }

    private static func parsePart(_ entry: Element, browsing: Bool) throws -> Part {
        let badge = try entry.firstMatching(".schedule-lesson-type-badge")?.text() ?? ""
        let type = ["Лек.": "LECTURE", "Лаб.": "LAB", "Упр.": "PRACTICE"][badge] ?? badge
        let remote = try entry.firstMatching(".badge-distance") != nil
        let teachers = try links(entry, field: "lecturer")
        let rooms = try links(entry, field: "classroom")
        let groups = try links(entry, field: "group")
        var title = clean(try entry.ownText())
        let tail = browsing ? #"(?:[,;]\s*)?(?:ауд\.|гр\.|группы?:)\s*$"# : #"\s*ауд\.$"#
        title = title.replacingOccurrences(of: tail, with: "", options: [.regularExpression, .caseInsensitive])
        let subgroup = #",?\s*п\.г\.\s*(\d+)\s*$"#
        var subsection = ""
        if let range = title.range(of: subgroup, options: .regularExpression) {
            subsection = title[range].filter(\.isNumber)
            title.removeSubrange(range)
        }
        title = unique(title.split(separator: ",").map { clean(String($0)) }.filter { !$0.isEmpty }).joined(separator: ", ")
        guard !title.isEmpty else { throw ScheduleError.malformedLesson }
        return Part(subject: Subject(title: title, type: type, remote: remote), subsection: subsection,
                    room: (rooms.map(\.label) + (remote ? ["REMOTE"] : [])).joined(separator: " / "),
                    teacher: teachers.map(\.label).joined(separator: ", "), groups: groups.map(\.label).joined(separator: ", "),
                    teacherLinks: teachers, roomLinks: rooms)
    }

    private static func links(_ entry: Element, field: String) throws -> [ScheduleOption] {
        try entry.select("a[href*=\"\(field)=\"]").array().compactMap { anchor in
            let href = try anchor.attr("href")
            guard let value = URLComponents(string: href)?.queryItems?.first(where: { $0.name == field })?.value,
                  !value.isEmpty, value.allSatisfy(\.isNumber) else { return nil }
            return ScheduleOption(value: value, label: clean(try anchor.text()))
        }
    }

    private static func clean(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func details(_ parts: [Part], _ key: KeyPath<Part, String>) -> String {
        let labels = unique(parts.map { $0[keyPath: key] }.filter { !$0.isEmpty })
        return labels.map { label in
            let groups = unique(parts.filter { $0[keyPath: key] == label }.map(\.subsection).filter { !$0.isEmpty })
            return labels.count > 1 && !groups.isEmpty ? "\(label) (\(groups.joined(separator: ",")))" : label
        }.joined(separator: " / ")
    }

    private static func unique<T: Hashable>(_ values: [T]) -> [T] {
        var seen = Set<T>()
        return values.filter { seen.insert($0).inserted }
    }
}

private extension Element {
    func firstMatching(_ selector: String) throws -> Element? {
        try select(selector).first()
    }
}
