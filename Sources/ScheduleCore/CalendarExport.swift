import Foundation

public enum CalendarExport {
    public static func day(_ date: Date, lessons: [Lesson], generatedAt: Date = Date()) -> Data {
        var lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Shhdule//Schedule//RU", "CALSCALE:GREGORIAN"]
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        for lesson in lessons {
            guard let interval = LessonTime(lesson.time)?.interval(on: date) else { continue }
            lines += [
                "BEGIN:VEVENT",
                "UID:\(lesson.id.uuidString)@shhdule",
                "DTSTAMP:\(formatter.string(from: generatedAt))",
                "DTSTART:\(formatter.string(from: interval.start))",
                "DTEND:\(formatter.string(from: interval.end))",
                "SUMMARY:\(escaped(lesson.title))",
                "LOCATION:\(escaped(lesson.rooms))",
                "DESCRIPTION:\(escaped([lesson.type, lesson.teachers, lesson.groups].filter { !$0.isEmpty }.joined(separator: "\n")))",
                "END:VEVENT"
            ]
        }
        lines.append("END:VCALENDAR")
        return Data((lines.map(folded).joined(separator: "\r\n") + "\r\n").utf8)
    }

    private static func escaped(_ value: String) -> String {
        value.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\r\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\n")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: ",", with: "\\,")
            .replacingOccurrences(of: ";", with: "\\;")
    }

    private static func folded(_ line: String) -> String {
        var result = ""
        var byteCount = 0
        for scalar in line.unicodeScalars {
            let count = scalar.utf8.count
            if byteCount + count > 75 {
                result += "\r\n "
                byteCount = 1
            }
            result.unicodeScalars.append(scalar)
            byteCount += count
        }
        return result
    }
}
