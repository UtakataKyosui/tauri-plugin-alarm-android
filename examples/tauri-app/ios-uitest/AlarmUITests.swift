import XCTest

final class AlarmUITests: XCTestCase {
  func testAlarmRings() throws {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "io.github.utakatakyosui.alarmexample")
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    app.launch()

    let setButton = app.webViews.buttons["1 分後に鳴らす"]
    XCTAssertTrue(setButton.waitForExistence(timeout: 30))
    setButton.tap()

    let allow = springboard.alerts.buttons["Allow"]
    // 起動直後のシミュレータは遅く、許可の画面が出るまで時間がかかることがある
    XCTAssertTrue(allow.waitForExistence(timeout: 60), app.debugDescription)
    allow.tap()

    // setAlarm の戻り値がログに出るまで待つ
    let result = app.webViews.staticTexts.containing(
      NSPredicate(format: "label CONTAINS '1 分後に鳴らす: '")
    ).firstMatch
    XCTAssertTrue(result.waitForExistence(timeout: 20), app.debugDescription)
    let trigger = try XCTUnwrap(
      result.label.firstMatch(of: /"triggerAtMs":(\d+)/).flatMap { Double($0.1) }, result.label)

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
    let delay = Date().timeIntervalSince1970 - trigger / 1000
    add(XCTAttachment(screenshot: XCUIScreen.main.screenshot()))
    XCTAssertTrue(rang, springboard.debugDescription)
    XCTAssertGreaterThan(delay, -1, "指定した時刻より前に鳴っています")
    print("アラームは指定時刻の \(delay) 秒後に表示されました")
    print("TEMP \(alarm.debugDescription)")
    print("TEMPSHOT \(XCUIScreen.main.screenshot().image.jpegData(compressionQuality: 0.05)!.base64EncodedString())")
  }
}
