import XCTest
@testable import ScheduleCore

final class UniversityContactsTests: XCTestCase {
    func testParsesDirectoryAndIgnoresUnrelatedTable() throws {
        let html = """
        <table><tr><td>Реклама</td><td>12-34</td><td>12-34-56</td><td>101</td></tr></table>
        <h2>Учебная часть</h2>
        <table>
          <tr><th>Название</th><th>Внутренний телефон</th><th>Городской телефон</th><th>Аудитория</th></tr>
          <tr><td colspan="4">Кафедра физики</td></tr>
          <tr><td>Диспетчер</td><td>12-34</td><td>12-34-56</td><td>101</td></tr>
          <tr><td>Диспетчер</td><td>12-34</td><td>12-34-56</td><td>101</td></tr>
          <tr><td>Стенд</td><td>12-35</td><td></td><td>102</td></tr>
        </table>
        """
        let entries = try UniversityContacts.parse(html)
        XCTAssertEqual(entries.count, 2)
        XCTAssertEqual(entries.first?.section, "Кафедра физики")
        XCTAssertEqual(entries.first?.dialURL?.absoluteString, "tel:+74912123456")
        XCTAssertNil(entries.last?.dialURL)
    }
}
