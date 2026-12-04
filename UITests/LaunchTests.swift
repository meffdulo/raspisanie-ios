import XCTest

final class LaunchTests: XCTestCase {
    func testFreshLaunchOpensAndClosesGroupCatalog() {
        let app = XCUIApplication()
        app.launch()
        let choose = app.buttons["choose-group"]
        XCTAssertTrue(choose.waitForExistence(timeout: 10))
        choose.tap()
        let close = app.buttons["Закрыть"]
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        close.tap()
        XCTAssertTrue(choose.waitForExistence(timeout: 10))
    }
}
