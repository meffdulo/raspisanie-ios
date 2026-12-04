import Foundation
import XCTest
@testable import ScheduleCore

final class CustomScheduleTests: XCTestCase {
    private let monday = ISO8601DateFormatter().date(from: "2026-11-29T21:00:00Z")!

    func testExpandsAndroidTemplateAndEscapesGroup() throws {
        let url = try XCTUnwrap(CustomScheduleSource.url(
            template: "https://example.org/{group}?week={week}", group: "А/Б &", monday: monday
        ))
        XCTAssertEqual(url.absoluteString, "https://example.org/%D0%90%2F%D0%91%20%26?week=2026-11-30")
        XCTAssertNil(CustomScheduleSource.url(template: "http://example.org/{group}/{week}", group: "1", monday: monday))
        XCTAssertNil(CustomScheduleSource.url(template: "https://name@example.org/{group}/{week}", group: "1", monday: monday))
    }

    func testParsesAndroidJSONFormat() throws {
        let json = Data("""
        {
          "version": 1, "group": "620", "week": "2026-11-30", "parity": "NUMERATOR",
          "days": [[{"time": "08:10-09:45", "title": "Информатика", "note": "Семинар"}], [], [], [], [], [], []],
          "bell_times": [["08:10-09:45"], [], [], [], [], [], []]
        }
        """.utf8)
        let week = try CustomScheduleSource.parse(json, group: "620", monday: monday)
        XCTAssertEqual(week.days[0].first?.note, "Семинар")
        XCTAssertEqual(week.bellTimes(for: 0), ["08:10–09:45"])
        XCTAssertTrue(week.bellTimes(for: 1).isEmpty)
        XCTAssertThrowsError(try CustomScheduleSource.parse(json, group: "621", monday: monday))
    }
}
