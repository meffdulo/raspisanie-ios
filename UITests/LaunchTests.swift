import XCTest

final class LaunchTests: XCTestCase {
    private func launchWithFixture(offlineAfterWeek: Bool = false) throws -> XCUIApplication {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "rsreu-610", withExtension: "html"))
        let app = XCUIApplication()
        app.launchEnvironment["SCHEDULE_TEST_HTML"] = try Data(contentsOf: url).base64EncodedString()
        if offlineAfterWeek { app.launchEnvironment["SCHEDULE_TEST_OFFLINE_AFTER_WEEK"] = "1" }
        app.launch()
        return app
    }

    func testCustomThemeCanBeSavedAndReopened() throws {
        let app = try launchWithFixture()
        let menu = app.buttons["Меню"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        menu.tap()
        let theme = app.buttons["Тема и виджеты"]
        XCTAssertTrue(theme.waitForExistence(timeout: 10))
        theme.tap()
        let custom = app.buttons["Своя тёмная"]
        XCTAssertTrue(custom.waitForExistence(timeout: 10))
        custom.tap()
        let color = app.buttons["Сбросить цвета"]
        if !color.isHittable { app.swipeUp() }
        XCTAssertTrue(color.waitForExistence(timeout: 10))
        app.buttons["Сохранить"].tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        menu.tap()
        XCTAssertTrue(theme.waitForExistence(timeout: 10))
        theme.tap()
        XCTAssertTrue(custom.waitForExistence(timeout: 10))
        XCTAssertTrue(custom.isSelected)
    }

    func testFreshLaunchClosesGroupCatalog() throws {
        let app = try launchWithFixture()
        let choose = app.buttons["choose-group"]
        XCTAssertTrue(choose.waitForExistence(timeout: 10))
        choose.tap()
        let close = app.buttons["Закрыть"]
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        close.tap()
        XCTAssertTrue(choose.waitForExistence(timeout: 10))
    }

    func testAddAndCompletePersonalTask() throws {
        let app = try launchWithFixture()
        let openTasks = app.buttons["open-tasks"]
        XCTAssertTrue(openTasks.waitForExistence(timeout: 10))
        openTasks.tap()
        let addTask = app.buttons["add-task"]
        XCTAssertTrue(addTask.waitForExistence(timeout: 10))
        addTask.tap()
        let title = app.textFields["task-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        title.tap()
        title.typeText("Lab report")
        app.buttons["Сохранить"].tap()
        let complete = app.buttons["Отметить выполненным"]
        XCTAssertTrue(complete.waitForExistence(timeout: 10), "Saving must create an open task.")
        complete.tap()
        XCTAssertTrue(app.buttons["Открыть задание заново"].waitForExistence(timeout: 10))
    }

    func testTaskMenuRequiresConfirmationBeforeDeleting() throws {
        let app = try launchWithFixture()
        let openTasks = app.buttons["open-tasks"]
        XCTAssertTrue(openTasks.waitForExistence(timeout: 10))
        openTasks.tap()
        let addTask = app.buttons["add-task"]
        XCTAssertTrue(addTask.waitForExistence(timeout: 10))
        addTask.tap()
        let title = app.textFields["task-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        title.tap()
        title.typeText("Keep this task")
        app.buttons["Сохранить"].tap()

        let actions = app.buttons["task-actions"]
        XCTAssertTrue(actions.waitForExistence(timeout: 10))
        actions.tap()
        let remove = app.buttons["Удалить"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 10))
        remove.tap()
        var confirmation = app.alerts["Удалить задание?"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 10))
        confirmation.buttons["Отмена"].tap()

        XCTAssertTrue(actions.exists)
        actions.tap()
        XCTAssertTrue(remove.waitForExistence(timeout: 10))
        remove.tap()
        confirmation = app.alerts["Удалить задание?"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 10))
        confirmation.buttons["Удалить"].tap()
        XCTAssertTrue(app.staticTexts["Нет заданий"].waitForExistence(timeout: 10))
    }

    func testOfflineRefreshKeepsTheLoadedDay() throws {
        let app = try launchWithFixture(offlineAfterWeek: true)
        let choose = app.buttons["choose-group"]
        XCTAssertTrue(choose.waitForExistence(timeout: 10))
        choose.tap()
        let group = app.buttons["610"]
        XCTAssertTrue(group.waitForExistence(timeout: 10))
        group.tap()
        let tuesday = app.buttons["вторник, 1 декабря"]
        XCTAssertTrue(tuesday.waitForExistence(timeout: 10))
        tuesday.tap()
        let lesson = app.staticTexts["Правовое регулирование инженерной деятельности"]
        XCTAssertTrue(lesson.waitForExistence(timeout: 10))
        app.buttons["refresh-schedule"].tap()
        XCTAssertTrue(app.staticTexts["Нет подключения к интернету. Проверьте сеть и обновите расписание."]
            .waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Сохранённое расписание"].exists)
        XCTAssertTrue(lesson.exists)
    }

    func testOpeningGroupShowsTheRightDayAndRejectsAnotherWeek() throws {
        let app = try launchWithFixture()
        let choose = app.buttons["choose-group"]
        XCTAssertTrue(choose.waitForExistence(timeout: 10))
        choose.tap()
        let group = app.buttons["610"]
        XCTAssertTrue(group.waitForExistence(timeout: 10))
        group.tap()
        let tuesday = app.buttons["вторник, 1 декабря"]
        XCTAssertTrue(tuesday.waitForExistence(timeout: 10))
        tuesday.tap()
        let lesson = app.staticTexts["Правовое регулирование инженерной деятельности"]
        XCTAssertTrue(lesson.waitForExistence(timeout: 10))
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Shhdule — расписание группы 610"
        attachment.lifetime = .keepAlways
        add(attachment)
        app.buttons["Следующая неделя"].tap()
        XCTAssertTrue(app.staticTexts["Сайт вернул расписание для другого запроса."].waitForExistence(timeout: 10))
        XCTAssertFalse(lesson.exists)
    }
}
