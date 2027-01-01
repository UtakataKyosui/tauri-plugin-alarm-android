import Foundation

struct SetAlarmArgs: Decodable {
  let id: Int32
  let title: String
  var message: String?
  let triggerAtMs: Int64
  var alarmType: String?
  var repeatIntervalMs: Int64?
  var soundUri: String?
  var repeatDaysOfWeek: [Int]?
}

struct CancelAlarmArgs: Decodable {
  let id: Int32
}

/// Rust 側の `AlarmInfo` と同じ形。UserDefaults への保存にも使う。
struct AlarmInfo: Codable, Equatable {
  let id: Int32
  let title: String
  var message: String?
  var triggerAtMs: Int64
  // AlarmKit は常に端末を起こして指定時刻に鳴らすため、この 2 つは固定値になる
  var alarmType = "RTC_WAKEUP"
  var exact = true
  var repeatIntervalMs: Int64?
  var soundUri: String?
  // スヌーズにはアプリ側のウィジェット拡張が必要なため、まだ対応していない
  var snoozeEnabled: Bool? = false
  var repeatDaysOfWeek: [Int]?
}

struct ListAlarmsResponse: Encodable {
  let alarms: [AlarmInfo]
}

struct CheckPermissionResponse: Encodable {
  let canScheduleExactAlarms: Bool
}

enum AlarmError: LocalizedError, Equatable {
  case unsupportedOS
  case notAuthorized
  case missingUsageDescription
  case invalidArgument(String)
  case unsupportedSchedule(String)

  var code: String {
    switch self {
    case .unsupportedOS: return "UNSUPPORTED_OS"
    case .notAuthorized: return "NOT_AUTHORIZED"
    case .missingUsageDescription: return "MISSING_USAGE_DESCRIPTION"
    case .invalidArgument: return "INVALID_ARGUMENT"
    case .unsupportedSchedule: return "UNSUPPORTED_SCHEDULE"
    }
  }

  var errorDescription: String? {
    switch self {
    case .unsupportedOS:
      return "アラームには iOS 26 以上が必要です"
    case .notAuthorized:
      return "アラームの使用が許可されていません"
    case .missingUsageDescription:
      return "Info.plist に NSAlarmKitUsageDescription がありません"
    case .invalidArgument(let message), .unsupportedSchedule(let message):
      return message
    }
  }
}
