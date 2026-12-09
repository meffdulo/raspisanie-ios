import Foundation

/// A small, versioned subset of the timetable written for the home-screen widget.
public struct WidgetSchedule: Codable, Equatable, Sendable {
    public struct Class: Codable, Equatable, Identifiable, Sendable {
        public let id: String
        public let title: String
        public let time: String
        public let room: String
        public let start: Date?
        public let end: Date?
    }
    public struct Day: Codable, Equatable, Sendable {
        public let date: Date
        public let classes: [Class]
    }
    public let label: String
    public private(set) var days: [Day] = []

    public init(label: String) { self.label = label }

    /// Only a fresh download may replace days that the widget already knows.
    public mutating func record(_ week: ScheduleWeek, monday: Date, now: Date = Date(), isFallback: Bool = false) {
        let start = UniversityCalendar.monday(containing: monday)
        let end = UniversityCalendar.addDays(7, to: start)
        let firstRetained = UniversityCalendar.addDays(-7, to: now)
        let lastRetained = UniversityCalendar.addDays(21, to: now)
        days.removeAll {
            $0.date < firstRetained || $0.date >= lastRetained || (!isFallback && ($0.date >= start && $0.date < end))
        }
        for (index, lessons) in week.days.prefix(7).enumerated() {
            let date = UniversityCalendar.addDays(index, to: start)
            guard date >= firstRetained, date < lastRetained,
                  !isFallback || day(containing: date) == nil else { continue }
            let classes = lessons.enumerated().map { position, lesson in
                let interval = LessonTime(lesson.time)?.interval(on: date)
                return Class(id: "\(date.timeIntervalSinceReferenceDate)-\(position)", title: lesson.title, time: lesson.time, room: lesson.rooms,
                             start: interval?.start, end: interval?.end)
            }
            days.append(Day(date: date, classes: classes))
        }
        days.sort { $0.date < $1.date }
    }

    public func day(containing date: Date) -> Day? {
        days.first { UniversityCalendar.calendar.isDate($0.date, inSameDayAs: date) }
    }

    /// Do not leap over days the app has not loaded; an unseen day may have an earlier class.
    public func nextClasses(after date: Date) -> [Class] {
        let day = UniversityCalendar.calendar.startOfDay(for: date)
        for offset in 0..<7 {
            guard let loaded = self.day(containing: UniversityCalendar.addDays(offset, to: day)) else { return [] }
            let classes = loaded.classes.filter { ($0.end ?? .distantPast) > date }
            guard let first = classes.compactMap(\.start).min() else { continue }
            return classes.filter { $0.start == first }
        }
        return []
    }
}
