import Foundation
import SwiftSoup

public struct UniversityContact: Codable, Hashable, Identifiable, Sendable {
    public let name: String
    public let section: String
    public let extensionNumber: String
    public let cityPhone: String
    public let room: String
    public var id: String { [section, name, extensionNumber, cityPhone, room].joined(separator: "\u{1F}") }

    public var dialURL: URL? {
        let first = cityPhone.split(separator: "\n").first.map(String.init) ?? cityPhone
        let digits = first.filter { $0.isASCII && $0.isNumber }
        let number: String
        switch digits.count {
        case 6: number = "74912" + digits
        case 11 where digits.hasPrefix("74912") || digits.hasPrefix("84912"):
            number = "7" + String(digits.dropFirst())
        default: return nil
        }
        return URL(string: "tel:+" + number)
    }
}

public enum UniversityContacts {
    public static let url = URL(string: "https://rsreu.ru/tel")!

    public static func parse(_ html: String) throws -> [UniversityContact] {
        let document = try SwiftSoup.parse(html)
        var contacts: [UniversityContact] = []
        for table in try document.select("table").array() {
            let rows = try table.select("tr").array().filter { row in
                var ancestor = row.parent()
                while let element = ancestor, element.tagName() != "table" {
                    ancestor = element.parent()
                }
                return ancestor === table
            }
            let cellsByRow = try rows.map { row in
                try row.children().array()
                    .filter { $0.tagName() == "td" || $0.tagName() == "th" }
                    .map { try $0.text().trimmingCharacters(in: .whitespacesAndNewlines) }
            }
            guard cellsByRow.contains(where: {
                let text = $0.joined(separator: " ").lowercased()
                return text.contains("внутренний телефон") && text.contains("городской телефон")
            }) else { continue }

            var section = ""
            if let heading = try table.previousElementSibling()?.text(), heading.count <= 160 {
                section = heading
            }
            for values in cellsByRow {
                let filled = values.filter { !$0.isEmpty }
                if filled.count == 1, let title = filled.first {
                    section = title
                } else if values.count >= 4, !values[0].isEmpty,
                          values[1].range(of: #"\d{2}[- ]?\d{2}"#, options: .regularExpression) != nil
                          || values[2].range(of: #"\d{2}[- ]?\d{2}[- ]?\d{2}"#, options: .regularExpression) != nil {
                    contacts.append(UniversityContact(name: values[0], section: section, extensionNumber: values[1],
                                                      cityPhone: values[2], room: values[3]))
                }
            }
        }
        var seen = Set<UniversityContact>()
        return contacts.filter { seen.insert($0).inserted }
    }
}
