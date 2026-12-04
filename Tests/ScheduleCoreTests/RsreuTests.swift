import Foundation
import XCTest
@testable import ScheduleCore

final class RsreuTests: XCTestCase {
    private let monday = ISO8601DateFormatter().date(from: "2026-11-29T21:00:00Z")!
    private let selection = ScheduleSelection(
        mode: .group, filters: ["faculty": "1"], option: ScheduleOption(value: "2206", label: "610")
    )

    private func fixture() throws -> String {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "rsreu-610", withExtension: "html", subdirectory: "Fixtures"))
        return try String(contentsOf: url, encoding: .utf8)
    }

    func testCalendarUsesMoscowAtWeekBoundary() {
        let previousDay = monday.addingTimeInterval(-1)
        XCTAssertEqual(UniversityCalendar.dayIndex(previousDay), 6)
        XCTAssertEqual(UniversityCalendar.monday(containing: monday), monday)
        XCTAssertEqual(UniversityCalendar.format(monday, as: "yyyy-MM-dd"), "2026-11-30")
    }

    func testLiveCatalogAndWeekFixture() throws {
        let html = try fixture()
        let catalog = try RsreuParser.catalog(html, mode: .group)
        XCTAssertTrue(catalog.filters.contains { $0.id == "faculty" })
        XCTAssertTrue(catalog.options.contains(selection.option))
        XCTAssertFalse(catalog.options.contains { $0.id == "0" })

        let week = try RsreuParser.week(html, selection: selection, monday: monday)
        XCTAssertEqual(week.days.count, 7)
        XCTAssertTrue(week.days[6].isEmpty)
        let lessons = week.days.flatMap { $0 }
        XCTAssertFalse(lessons.isEmpty)
        XCTAssertTrue(lessons.contains { !$0.roomLinks.isEmpty && !$0.teacherLinks.isEmpty })
        XCTAssertTrue(week.bellTimes.contains("08:10–09:45"))
    }

    func testRejectsWrongWeekAndWrongGroup() throws {
        let html = try fixture()
        let otherGroup = ScheduleSelection(mode: .group, filters: selection.filters, option: .init(value: "2207", label: "610М"))
        XCTAssertThrowsError(try RsreuParser.week(html, selection: otherGroup, monday: monday)) {
            XCTAssertEqual($0 as? ScheduleError, .mismatchedSelection)
        }
        XCTAssertThrowsError(try RsreuParser.week(html, selection: selection, monday: UniversityCalendar.addDays(7, to: monday))) {
            XCTAssertEqual($0 as? ScheduleError, .mismatchedSelection)
        }
    }

    func testCachePersistsOnlyTheRequestedWeek() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("cache.json")
        let cache = ScheduleCache(file: file)
        let week = try RsreuParser.week(fixture(), selection: selection, monday: monday)
        try await cache.store(week, for: selection, monday: monday)

        let reopened = ScheduleCache(file: file)
        let matching = await reopened.snapshot(for: selection, monday: monday)
        let another = await reopened.snapshot(for: selection, monday: UniversityCalendar.addDays(7, to: monday))
        XCTAssertEqual(matching?.week.bellTimes, week.bellTimes)
        XCTAssertNil(another)
    }

    func testSelectionURLUsesModeAndEncodesFilters() throws {
        let teacher = ScheduleSelection(mode: .lecturer, filters: ["q": "А & Б"], option: .init(value: "33", label: ""))
        let url = RsreuSource().url(for: teacher, monday: monday)
        XCTAssertEqual(url.path, "/schedule-frame/lecturer")
        let items = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertTrue(items.contains(URLQueryItem(name: "q", value: "А & Б")))
        XCTAssertTrue(items.contains(URLQueryItem(name: "date", value: "2026-11-30")))
    }
}
