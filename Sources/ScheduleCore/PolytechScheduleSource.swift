import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(FoundationXML)
import FoundationXML
#endif
import ZIPFoundation

public struct PolytechScheduleSource: ScheduleSource {
    private static let endpoint = URL(string: "https://docs.google.com/spreadsheets/d/1J-MYMkLkA6PrxT-OAyjCfzQcs7h7xhfp2OpIKwDej9Q")!

    public init() {}

    public func catalog(mode: ScheduleMode, filters: [String: String]) async throws -> ScheduleCatalog {
        guard mode == .polytech else { throw ScheduleError.mismatchedSelection }
        let workbook = try await download()
        let options = try workbook.sheetNames().map { ScheduleOption(value: $0, label: $0) }
        return ScheduleCatalog(filters: [], options: options)
    }

    public func week(for selection: ScheduleSelection, monday: Date) async throws -> ScheduleWeek {
        guard selection.mode == .polytech else { throw ScheduleError.mismatchedSelection }
        return try await download().week(group: selection.option.value, monday: monday)
    }

    public func url(for selection: ScheduleSelection, monday: Date) -> URL? {
        selection.mode == .polytech ? Self.endpoint.appendingPathComponent("htmlview") : nil
    }

    private func download() async throws -> PolytechWorkbook {
        let endpoint = Self.endpoint.appendingPathComponent("export")
        var url = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
        url.queryItems = [URLQueryItem(name: "format", value: "xlsx")]
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url.url!, timeoutInterval: 15))
        guard let response = response as? HTTPURLResponse else { throw ScheduleError.invalidResponse }
        guard response.statusCode == 200 else { throw ScheduleError.httpStatus(response.statusCode) }
        return try PolytechWorkbook(data)
    }
}

final class PolytechWorkbook {
    private let archive: Archive
    private var bytesRead: UInt64 = 0

    init(_ data: Data) throws {
        guard data.count <= 8 * 1024 * 1024 else { throw ScheduleError.invalidResponse }
        archive = try Archive(data: data, accessMode: .read)
    }

    func sheetNames() throws -> [String] {
        try sheets().compactMap { $0.attributes["name"] }
    }

    func week(group: String, monday: Date) throws -> ScheduleWeek {
        let matches = try sheets().filter {
            let name = $0.attributes["name"] ?? ""
            return name.caseInsensitiveCompare(group) == .orderedSame
                || name.split(separator: " ").first.map(String.init)?.caseInsensitiveCompare(group) == .orderedSame
        }
        guard matches.count == 1, let reference = matches.first?.attributes["r:id"] else {
            throw ScheduleError.mismatchedSelection
        }
        let relations = try xml("xl/_rels/workbook.xml.rels").children("Relationship")
        guard let target = relations.first(where: { $0.attributes["Id"] == reference })?.attributes["Target"] else {
            throw ScheduleError.unexpectedFormat
        }
        let path = target.hasPrefix("/") ? String(target.dropFirst()) : "xl/\(target)"
        guard path.hasPrefix("xl/worksheets/"), !path.split(separator: "/").contains("..") else {
            throw ScheduleError.unexpectedFormat
        }
        let strings = try archive["xl/sharedStrings.xml"].map { _ in
            try xml("xl/sharedStrings.xml").children("si").map { $0.descendants("t").map(\.text).joined() }
        } ?? []
        let sheet = try xml(path)
        let cells = readCells(sheet, strings: strings)
        let links = try readLinks(sheet, path: path)
        let styles = try xml("xl/styles.xml")
        let fills = styles.child("fills")?.children("fill").map {
            String(($0.descendants("fgColor").first?.attributes["rgb"] ?? "").suffix(6)).uppercased()
        } ?? []
        let fillIDs = styles.child("cellXfs")?.children("xf").map { Int($0.attributes["fillId"] ?? "") ?? 0 } ?? []
        return try schedule(cells, fills: fills, fillIDs: fillIDs, links: links, monday: monday)
    }

    private struct Cell {
        let text: String
        let style: Int
    }

    private func sheets() throws -> [WorkbookNode] {
        try xml("xl/workbook.xml").child("sheets")?.children("sheet") ?? []
    }

    private func xml(_ path: String) throws -> WorkbookNode {
        guard let entry = archive[path], entry.type == .file,
              entry.uncompressedSize <= 32 * 1024 * 1024 - bytesRead else {
            throw ScheduleError.unexpectedFormat
        }
        var data = Data()
        _ = try archive.extract(entry) { chunk in
            guard UInt64(chunk.count) <= 32 * 1024 * 1024 - bytesRead else {
                throw ScheduleError.unexpectedFormat
            }
            bytesRead += UInt64(chunk.count)
            data.append(chunk)
        }
        return try WorkbookXML.parse(data)
    }

    private func readCells(_ sheet: WorkbookNode, strings: [String]) -> [String: Cell] {
        var cells: [String: Cell] = [:]
        for cell in sheet.child("sheetData")?.descendants("c") ?? [] {
            guard let reference = cell.attributes["r"] else { continue }
            let raw = cell.child("v")?.text ?? ""
            let value: String
            switch cell.attributes["t"] {
            case "s":
                let index = Int(raw) ?? -1
                value = strings.indices.contains(index) ? strings[index] : ""
            case "inlineStr":
                value = cell.descendants("t").map(\.text).joined()
            default:
                value = raw
            }
            cells[reference] = Cell(text: value.trimmingCharacters(in: .whitespacesAndNewlines),
                                    style: Int(cell.attributes["s"] ?? "") ?? 0)
        }
        return cells
    }

    private func readLinks(_ sheet: WorkbookNode, path: String) throws -> [String: String] {
        let path = URL(fileURLWithPath: path, relativeTo: URL(fileURLWithPath: "/"))
        let relationshipPath = "xl/worksheets/_rels/\(path.lastPathComponent).rels"
        guard archive[relationshipPath] != nil else { return [:] }
        var targets: [String: String] = [:]
        for node in try xml(relationshipPath).children("Relationship") {
            guard node.attributes["Type"]?.hasSuffix("/hyperlink") == true,
                  node.attributes["TargetMode"] == "External",
                  let id = node.attributes["Id"], let link = node.attributes["Target"],
                  let scheme = URL(string: link)?.scheme, ["https", "http"].contains(scheme) else { continue }
            targets[id] = link
        }
        var result: [String: String] = [:]
        for node in sheet.child("hyperlinks")?.children("hyperlink") ?? [] {
            if let cell = node.attributes["ref"], let identifier = node.attributes["r:id"] {
                result[cell] = targets[identifier]
            }
        }
        return result
    }

    private func schedule(_ cells: [String: Cell], fills: [String], fillIDs: [Int],
                          links: [String: String], monday: Date) throws -> ScheduleWeek {
        func value(_ column: String, _ row: Int) -> String { cells["\(column)\(row)"]?.text ?? "" }
        let maxRow = cells.keys.compactMap { Int($0.drop(while: \.isLetter)) }.max() ?? 0
        guard (7...5000).contains(maxRow),
              let legend = (7...maxRow).first(where: {
                  value("C", $0).localizedCaseInsensitiveContains("числитель")
                      && value("D", $0).localizedCaseInsensitiveContains("знаменатель")
              }) else { throw ScheduleError.unexpectedFormat }
        let years = matches(#"(20[0-9]{2})\s*[-–]\s*(20[0-9]{2})"#, in: value("C", 3)).first
        let year = UniversityCalendar.format(monday, as: "yyyy")
        let month = UniversityCalendar.calendar.component(.month, from: monday)
        guard let years else { throw ScheduleError.unexpectedFormat }
        guard years[month >= 8 ? 1 : 2] == year, legend < maxRow else {
            throw ScheduleError.weekNotInWorkbook
        }
        let sunday = UniversityCalendar.addDays(6, to: monday)
        let dates = [monday, sunday].map { UniversityCalendar.format($0, as: "dd.MM") }.joined(separator: "-")
        let weekRows = (legend + 1)...maxRow
        let numerator = weekRows.contains { value("C", $0) == dates }
        let denominator = weekRows.contains { value("D", $0) == dates }
        guard numerator || denominator else { throw ScheduleError.weekNotInWorkbook }
        guard numerator != denominator else { throw ScheduleError.unexpectedFormat }

        let weekdays = (0..<7).map {
            UniversityCalendar.format(UniversityCalendar.addDays($0, to: monday), as: "EEEE", locale: "ru_RU").capitalized
        }
        var days = Array(repeating: [Lesson](), count: 7)
        var bells = Array(repeating: [String](), count: 7)
        var activeDay: Int?
        var time: String?
        var slotRow = 0
        for row in 6..<legend {
            let dayLabel = value("A", row)
            if dayLabel == "д/н" {
                activeDay = nil
                time = nil
            } else if let newDay = weekdays.firstIndex(of: dayLabel) {
                activeDay = newDay
                time = nil
            }
            guard let day = activeDay else { continue }
            let rawTime = value("B", row)
            if !rawTime.isEmpty {
                guard let parts = matches(#"^([0-9]{1,2})[:.]([0-9]{2})\s*[-–]\s*([0-9]{1,2})[:.]([0-9]{2})$"#, in: rawTime).first else {
                    throw ScheduleError.unexpectedFormat
                }
                let formatted = "\(parts[1].count == 1 ? "0" : "")\(parts[1]):\(parts[2])–\(parts[3].count == 1 ? "0" : "")\(parts[3]):\(parts[4])"
                guard LessonTime(formatted) != nil else { throw ScheduleError.unexpectedFormat }
                time = formatted
                slotRow = row
                bells[day].append(formatted)
            }
            let title = value("D", row)
            let rawNote = value("C", row)
            let link = links["C\(row)"]
            guard !title.isEmpty || !rawNote.isEmpty || link != nil else { continue }
            guard let time, row - slotRow <= 1 else { throw ScheduleError.unexpectedFormat }
            let style = cells["\(title.isEmpty ? "C" : "D")\(row)"]?.style ?? 0
            let fill = fillIDs.indices.contains(style) ? fillIDs[style] : 0
            let color = fills.indices.contains(fill) ? fills[fill] : ""
            let blue = ["DEEAF6", "BDD6EE"].contains(color)
            guard blue || ["", "FFFFFF", "F2F2F2"].contains(color) else { throw ScheduleError.unexpectedFormat }
            guard blue == denominator else { continue }
            let date = UniversityCalendar.addDays(day, to: monday)
            let dated = matches(#"(?<![0-9])([0-9]{1,2})\.([0-9]{1,2})\.([0-9]{4}|[0-9]{2})(?![0-9])"#, in: rawNote)
            let includeNote = dated.isEmpty || dated.contains { parts in
                let year = parts[3].count == 2 ? "20\(parts[3])" : parts[3]
                return year == UniversityCalendar.format(date, as: "yyyy")
                    && Int(parts[2]) == UniversityCalendar.calendar.component(.month, from: date)
                    && Int(parts[1]) == UniversityCalendar.calendar.component(.day, from: date)
            }
            let note = includeNote ? [rawNote, link ?? ""].filter { !$0.isEmpty }.joined(separator: "\n") : ""
            guard !title.isEmpty || !note.isEmpty else { continue }
            let type = value("G", row)
            days[day].append(Lesson(id: UUID(), time: time, title: title,
                type: ["Л": "LECTURE", "Лаб": "LAB", "Лаб.": "LAB", "ПЗ": "PRACTICE"][type] ?? type,
                rooms: value("F", row), teachers: value("E", row), groups: "",
                teacherLinks: [], roomLinks: [], note: note.isEmpty ? nil : note))
        }
        return ScheduleWeek(days: days, bellTimes: [], parity: numerator ? "NUMERATOR" : "DENOMINATOR", dayBellTimes: bells)
    }

    private func matches(_ pattern: String, in text: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
            (0..<match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } ?? "" }
        }
    }
}

private final class WorkbookNode {
    let name: String
    let attributes: [String: String]
    var nodes: [WorkbookNode] = []
    var text = ""

    init(_ name: String, attributes: [String: String] = [:]) {
        self.name = name
        self.attributes = attributes
    }

    func child(_ name: String) -> WorkbookNode? { nodes.first { $0.name == name } }
    func children(_ name: String) -> [WorkbookNode] { nodes.filter { $0.name == name } }
    func descendants(_ name: String) -> [WorkbookNode] {
        nodes.flatMap { node in
            node.name == name ? [node] + node.descendants(name) : node.descendants(name)
        }
    }
}

private final class WorkbookXML: NSObject, XMLParserDelegate {
    private let root = WorkbookNode("root")
    private var stack: [WorkbookNode] = []

    static func parse(_ data: Data) throws -> WorkbookNode {
        guard let content = String(data: data, encoding: .utf8), !content.contains("<!DOCTYPE"),
              !content.contains("<!ENTITY"), !content.contains("\0") else { throw ScheduleError.unexpectedFormat }
        let delegate = WorkbookXML()
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        delegate.stack = [delegate.root]
        parser.delegate = delegate
        guard parser.parse(), let root = delegate.root.nodes.first else { throw ScheduleError.unexpectedFormat }
        return root
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
                attributes: [String: String]) {
        guard stack.count <= 64 else {
            parser.abortParsing()
            return
        }
        let node = WorkbookNode(name, attributes: attributes)
        stack.last?.nodes.append(node)
        stack.append(node)
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        stack.last?.text.append(string)
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        _ = stack.popLast()
    }
}
