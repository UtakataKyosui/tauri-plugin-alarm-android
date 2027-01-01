import Foundation

private let dayMs: Int64 = 24 * 60 * 60 * 1000

/// AlarmKit で表せる鳴らし方。AlarmKit には「一度だけ」と「毎週の曜日と時分」しかない。
enum AlarmPlan: Equatable {
  case once(Date)
  /// days は 0=日, 1=月, ..., 6=土
  case weekly(hour: Int, minute: Int, days: [Int])
}

// MARK: - ID

// AlarmKit はアラームを UUID で区別する。数値の ID を末尾 32 ビットに埋め込むことで、
// 対応表を持たずに相互変換できるようにする（UUID はアプリごとに独立している）。
private let uuidPrefix = "74617572-692D-8000-8000-0000"

func alarmUUID(for id: Int32) -> UUID {
  UUID(uuidString: uuidPrefix + String(format: "%08X", UInt32(bitPattern: id)))!
}

func alarmId(from uuid: UUID) -> Int32? {
  let string = uuid.uuidString
  guard string.hasPrefix(uuidPrefix), let raw = UInt32(string.suffix(8), radix: 16) else {
    return nil
  }
  return Int32(bitPattern: raw)
}

// MARK: - スケジュール

/// JS から渡された設定を AlarmKit で表せる形に変換する。
/// 表せない設定は、黙って別の時刻に鳴らさずエラーにする。
func makePlan(_ args: SetAlarmArgs, now: Date, calendar: Calendar) throws -> AlarmPlan {
  if args.alarmType?.hasPrefix("ELAPSED_REALTIME") == true {
    throw AlarmError.unsupportedSchedule("iOS では alarmType に \(args.alarmType!) を指定できません")
  }

  let trigger = Date(timeIntervalSince1970: Double(args.triggerAtMs) / 1000)
  let triggerDay = calendar.component(.weekday, from: trigger) - 1
  // Android 側と同じく、空配列は未指定として扱う
  var days = args.repeatDaysOfWeek.map { Set($0).sorted() } ?? []

  if let interval = args.repeatIntervalMs {
    guard days.isEmpty else {
      throw AlarmError.invalidArgument("repeatIntervalMs と repeatDaysOfWeek は同時に指定できません")
    }
    switch interval {
    case dayMs: days = Array(0...6)
    case 7 * dayMs: days = [triggerDay]
    default:
      throw AlarmError.unsupportedSchedule(
        "iOS の repeatIntervalMs は 1 日 (86400000) か 7 日 (604800000) だけに対応しています")
    }
  }

  guard !days.isEmpty else {
    guard trigger > now else {
      throw AlarmError.invalidArgument("triggerAtMs が過去の時刻です")
    }
    return .once(trigger)
  }

  guard days.allSatisfy({ (0...6).contains($0) }) else {
    throw AlarmError.invalidArgument("repeatDaysOfWeek は 0 (日) から 6 (土) で指定してください")
  }

  let hour = calendar.component(.hour, from: trigger)
  let minute = calendar.component(.minute, from: trigger)
  // AlarmKit の繰り返しには開始日がなく、必ず直近の該当曜日から鳴り始める
  if days.contains(triggerDay),
    let next = nextOccurrence(hour: hour, minute: minute, days: days, after: now, calendar: calendar),
    trigger.timeIntervalSince(next) >= 60
  {
    throw AlarmError.unsupportedSchedule(
      "iOS の繰り返しアラームは開始日を先に延ばせません。triggerAtMs には次に鳴る時刻を指定してください")
  }
  return .weekly(hour: hour, minute: minute, days: days)
}

func nextOccurrence(hour: Int, minute: Int, days: [Int], after now: Date, calendar: Calendar) -> Date? {
  days.compactMap { day in
    calendar.nextDate(
      after: now,
      matching: DateComponents(hour: hour, minute: minute, second: 0, weekday: day + 1),
      matchingPolicy: .nextTime)
  }.min()
}
