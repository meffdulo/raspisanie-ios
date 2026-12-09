import Foundation

public struct LessonTime: Equatable, Sendable {
    public let startMinute: Int
    public let endMinute: Int

    public init?(_ label: String) {
        let bounds = label.replacingOccurrences(of: "-", with: "–").split(separator: "–", omittingEmptySubsequences: false)
        guard bounds.count == 2,
              let start = Self.minute(bounds[0]), let end = Self.minute(bounds[1]), start < end else {
            return nil
        }
        startMinute = start
        endMinute = end
    }

    public func interval(on date: Date) -> DateInterval {
        let midnight = UniversityCalendar.calendar.startOfDay(for: date)
        return DateInterval(start: midnight.addingTimeInterval(Double(startMinute) * 60),
                            end: midnight.addingTimeInterval(Double(endMinute) * 60))
    }

    private static func minute(_ time: Substring) -> Int? {
        let parts = time.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2,
              parts.allSatisfy({ $0.count == 2 && $0.utf8.allSatisfy { (48...57).contains($0) } }),
              let hour = Int(parts[0]), let minute = Int(parts[1]), hour < 24, minute < 60 else {
            return nil
        }
        return hour * 60 + minute
    }
}
