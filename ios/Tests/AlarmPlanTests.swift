import XCTest

@testable import tauri_plugin_alarm

final class AlarmPlanTests: XCTestCase {
  private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
    return calendar
  }()

  /// 2027 年 1 月の日時。1 月 3 日が日曜日。
  private func jan(_ day: Int, _ hour: Int, _ minute: Int = 0, _ second: Int = 0) -> Date {
    calendar.date(
      from: DateComponents(
        year: 2027, month: 1, day: day, hour: hour, minute: minute, second: second))!
  }

  private func plan(
    at trigger: Date, now: Date, type: String? = nil, interval: Int64? = nil, days: [Int]? = nil
  ) throws -> AlarmPlan {
    try makePlan(
      SetAlarmArgs(
        id: 1, title: "t", triggerAtMs: Int64(trigger.timeIntervalSince1970 * 1000),
        alarmType: type, repeatIntervalMs: interval, repeatDaysOfWeek: days),
      now: now, calendar: calendar)
  }

  private func assertCode(
    _ code: String, line: UInt = #line, _ body: @autoclosure () throws -> AlarmPlan
  ) {
    XCTAssertThrowsError(try body(), line: line) {
      XCTAssertEqual(($0 as? AlarmError)?.code, code, line: line)
    }
  }

  func testIdRoundTripsThroughUUID() {
    for id: Int32 in [0, 1, 42, -1, .max, .min] {
      XCTAssertEqual(alarmId(from: alarmUUID(for: id)), id)
    }
    XCTAssertNotEqual(alarmUUID(for: 1), alarmUUID(for: -1))
    XCTAssertNil(alarmId(from: UUID()))
  }

  func testOnce() throws {
    XCTAssertEqual(try plan(at: jan(4, 7, 0, 30), now: jan(3, 7)), .once(jan(4, 7, 0, 30)))
    XCTAssertEqual(try plan(at: jan(4, 7), now: jan(3, 7), days: []), .once(jan(4, 7)))
    assertCode("INVALID_ARGUMENT", try plan(at: jan(3, 6), now: jan(3, 7)))
  }

  func testIntervals() throws {
    let day: Int64 = 86_400_000
    XCTAssertEqual(
      try plan(at: jan(4, 7, 30), now: jan(3, 8), interval: day),
      .weekly(hour: 7, minute: 30, days: [0, 1, 2, 3, 4, 5, 6]))
    XCTAssertEqual(
      try plan(at: jan(4, 7), now: jan(3, 7), interval: 7 * day),
      .weekly(hour: 7, minute: 0, days: [1]))
    assertCode("UNSUPPORTED_SCHEDULE", try plan(at: jan(4, 7), now: jan(3, 7), interval: 14 * day))
    assertCode("UNSUPPORTED_SCHEDULE", try plan(at: jan(4, 7), now: jan(3, 7), interval: 0))
    assertCode(
      "INVALID_ARGUMENT", try plan(at: jan(4, 7), now: jan(3, 7), interval: day, days: [1]))
  }

  func testDaysOfWeek() throws {
    XCTAssertEqual(
      try plan(at: jan(4, 7), now: jan(3, 7), days: [5, 1, 1, 3]),
      .weekly(hour: 7, minute: 0, days: [1, 3, 5]))
    // 過去の時刻や該当しない曜日でも、時分だけを使って次の該当曜日から始める（Android と同じ）
    XCTAssertEqual(
      try plan(at: jan(1, 7), now: jan(3, 7), days: [5]), .weekly(hour: 7, minute: 0, days: [5]))
    XCTAssertEqual(
      try plan(at: jan(10, 7), now: jan(3, 7), days: [1]), .weekly(hour: 7, minute: 0, days: [1]))
    assertCode("INVALID_ARGUMENT", try plan(at: jan(4, 7), now: jan(3, 7), days: [7]))
  }

  func testRepeatCannotStartLaterThanNextOccurrence() throws {
    assertCode("UNSUPPORTED_SCHEDULE", try plan(at: jan(11, 7), now: jan(3, 7), days: [1]))
    assertCode(
      "UNSUPPORTED_SCHEDULE", try plan(at: jan(6, 7), now: jan(3, 7), interval: 86_400_000))
    // 秒は切り捨てられるだけなので、1 分未満のずれは許す
    XCTAssertNoThrow(try plan(at: jan(4, 7, 0, 59), now: jan(3, 7), days: [1]))
  }

  func testUnsupportedAlarmType() {
    assertCode(
      "UNSUPPORTED_SCHEDULE", try plan(at: jan(4, 7), now: jan(3, 7), type: "ELAPSED_REALTIME"))
  }

  func testNextOccurrence() {
    func next(_ now: Date, _ days: [Int]) -> Date? {
      nextOccurrence(hour: 7, minute: 0, days: days, after: now, calendar: calendar)
    }
    XCTAssertEqual(next(jan(3, 6), [0, 1]), jan(3, 7))
    XCTAssertEqual(next(jan(3, 7), [0]), jan(10, 7))
    XCTAssertEqual(next(jan(3, 8), [5, 2]), jan(5, 7))
  }

  func testAlarmInfoUsesTheKeysRustExpects() throws {
    let info = AlarmInfo(id: 1, title: "t", triggerAtMs: 5)
    let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(info)) as? [String: Any]
    XCTAssertEqual(
      json.map { Set($0.keys) },
      ["id", "title", "triggerAtMs", "alarmType", "exact", "snoozeEnabled"])
  }
}
