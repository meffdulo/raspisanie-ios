import Foundation
import XCTest
@testable import ScheduleCore

final class CalendarTests: XCTestCase {
    func testLessonTimeValidationAndDayExport() throws {
        XCTAssertNil(LessonTime("10:60–12:00"))
        XCTAssertNil(LessonTime("13:00–12:00"))
        XCTAssertNil(LessonTime("13:00––15:00"))
        let monday = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-29T21:00:00Z"))
        let lesson = Lesson(id: UUID(), time: "08:10–09:45",
                            title: "Теория, практика; " + String(repeating: "я", count: 40),
                            type: "LECTURE", rooms: "101", teachers: "Преподаватель", groups: "",
                            teacherLinks: [], roomLinks: [])
        let bytes = CalendarExport.day(monday, lessons: [lesson], generatedAt: monday)
        let calendar = try XCTUnwrap(String(data: bytes, encoding: .utf8))
        XCTAssertTrue(calendar.contains("DTSTART:20261130T051000Z"))
        XCTAssertTrue(calendar.contains("DTEND:20261130T064500Z"))
        XCTAssertTrue(calendar.contains("SUMMARY:Теория\\, практика\\; "))
        XCTAssertTrue(calendar.contains("\r\n "))
        XCTAssertTrue(calendar.components(separatedBy: "\r\n").allSatisfy { $0.utf8.count <= 75 })
    }
}
