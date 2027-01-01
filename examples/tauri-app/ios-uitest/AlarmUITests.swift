import XCTest

final class AlarmUITests: XCTestCase {
  func testAlarmRings() {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "io.github.utakatakyosui.alarmexample")
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    app.launch()

    let setButton = app.webViews.buttons["1 分後に鳴らす"]
    XCTAssertTrue(setButton.waitForExistence(timeout: 30))
    setButton.tap()

    let allow = springboard.alerts.buttons["Allow"]
    XCTAssertTrue(allow.waitForExistence(timeout: 20), springboard.debugDescription)
    allow.tap()

    // setAlarm の戻り値がログに出るまで待つ
    let result = app.webViews.staticTexts.containing(
      NSPredicate(format: "label CONTAINS '1 分後に鳴らす: '")
    ).firstMatch
    XCTAssertTrue(result.waitForExistence(timeout: 20), app.debugDescription)
    XCTAssertTrue(result.label.contains("triggerAtMs"), result.label)

    app.webViews.buttons["一覧"].tap()
    let list = app.webViews.staticTexts.containing(
      NSPredicate(format: "label CONTAINS '一覧: '")
    ).firstMatch
    XCTAssertTrue(list.waitForExistence(timeout: 10))
    XCTAssertTrue(list.label.contains("テストアラーム"), list.label)

    XCUIDevice.shared.press(.home)
    let alarm = springboard.descendants(matching: .any).matching(
      NSPredicate(format: "label CONTAINS 'テストアラーム'")
    ).firstMatch
    let rang = alarm.waitForExistence(timeout: 90)
    add(XCTAttachment(screenshot: XCUIScreen.main.screenshot()))
    XCTAssertTrue(rang, springboard.debugDescription)
  }
}
