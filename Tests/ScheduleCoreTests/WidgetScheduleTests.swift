import Foundation
import XCTest
@testable import ScheduleCore

final class WidgetScheduleTests: XCTestCase {
    private let monday = Date(timeIntervalSince1970: 1795986000) // 2026-11-30 00:00 Moscow

    private func week(_ schedule: [[Lesson]]) -> ScheduleWeek {
        ScheduleWeek(days: schedule, bellTimes: [], parity: "")
    }

    private func lesson(_ title: String, _ time: String = "08:30–10:05") -> Lesson {
        Lesson(id: UUID(), time: time, title: title, type: "", rooms: "101",
               teachers: "", groups: "", teacherLinks: [], roomLinks: [])
    }

    func testUsesMoscowDayAndDoesNotShowFinishedLessons() throws {
        let start = UniversityCalendar.monday(containing: monday)
        let tue = UniversityCalendar.addDays(1, to: start)
        var schedule = WidgetSchedule(label: "610")
        schedule.record(week([[lesson("Лабораторная")], [lesson("Практика")]]), monday: start, now: start)
        XCTAssertEqual(schedule.nextClasses(after: start).map(\.title), ["Лабораторная"])
        XCTAssertEqual(schedule.nextClasses(after: start.addingTimeInterval(10 * 3600 + 5 * 60)).map(\.title), ["Практика"])
        XCTAssertEqual(schedule.day(containing: tue)?.classes.first?.room, "101")
        XCTAssertNil(schedule.day(containing: UniversityCalendar.addDays(2, to: start)))
        XCTAssertEqual(try JSONDecoder().decode(WidgetSchedule.self, from: JSONEncoder().encode(schedule)), schedule)
    }

    func testDoesNotSkipUnknownDayAndDoesNotMistakeItForEmptyDay() {
        let start = UniversityCalendar.monday(containing: monday)
        let later = UniversityCalendar.addDays(7, to: start)
        var schedule = WidgetSchedule(label: "610")
        schedule.record(week([[]]), monday: start, now: start)
        schedule.record(week([[lesson("Дальняя пара")]]), monday: later, now: start)
        XCTAssertEqual(schedule.day(containing: start)?.classes.count, 0)
        XCTAssertTrue(schedule.nextClasses(after: start).isEmpty)
        XCTAssertEqual(schedule.nextClasses(after: later).map(\.title), ["Дальняя пара"])
    }

    func testOfflineFallbackCannotReplaceKnownDaysButCanFillMissingOnes() {
        let start = UniversityCalendar.monday(containing: monday)
        let tue = UniversityCalendar.addDays(1, to: start)
        var schedule = WidgetSchedule(label: "610")
        schedule.record(week([[lesson("Новая пара")]]), monday: start, now: start)
        schedule.record(week([[], [lesson("Пара из кэша")]]), monday: start, now: start, isFallback: true)
        XCTAssertEqual(schedule.day(containing: start)?.classes.map(\.title), ["Новая пара"])
        XCTAssertEqual(schedule.nextClasses(after: start).map(\.title), ["Новая пара"])
        XCTAssertEqual(schedule.day(containing: tue)?.classes.map(\.title), ["Пара из кэша"])

        schedule.record(week([[], []]), monday: start, now: start)
        XCTAssertEqual(schedule.day(containing: start)?.classes.count, 0)
        XCTAssertTrue(schedule.nextClasses(after: start).isEmpty)
    }

    func testRepeatedDownloadDoesNotChangeWidgetWithNewLessonUUIDs() {
        let start = UniversityCalendar.monday(containing: monday)
        var schedule = WidgetSchedule(label: "610")
        schedule.record(week([[lesson("Лабораторная")]]), monday: start, now: start)
        let previous = schedule
        schedule.record(week([[lesson("Лабораторная")]]), monday: start, now: start)
        XCTAssertEqual(schedule, previous)
    }
}
