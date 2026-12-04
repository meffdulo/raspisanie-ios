import Foundation
import XCTest
@testable import ScheduleCore

final class PolytechTests: XCTestCase {
    func testReadsPublishedWorksheetForBothParities() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "polytech", withExtension: "xlsx", subdirectory: "Fixtures"))
        let workbook = try PolytechWorkbook(Data(contentsOf: url))
        XCTAssertTrue(try workbook.sheetNames().contains("261Р01 ИНФ"))
        let monday = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-29T21:00:00Z"))
        let denominator = try workbook.week(group: "261Р01 ИНФ", monday: monday)
        let numerator = try workbook.week(group: "261Р01", monday: UniversityCalendar.addDays(-7, to: monday))
        XCTAssertEqual(denominator.parity, "DENOMINATOR")
        XCTAssertEqual(numerator.parity, "NUMERATOR")
        XCTAssertEqual(denominator.days.count, 7)
        XCTAssertFalse(denominator.days.flatMap { $0 }.isEmpty)
        XCTAssertFalse(numerator.days.flatMap { $0 }.isEmpty)
        XCTAssertTrue((0..<7).contains { !numerator.bellTimes(for: $0).isEmpty })
    }
}
