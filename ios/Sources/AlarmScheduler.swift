import ActivityKit
import AlarmKit
import Foundation
import SwiftUI

@available(iOS 26.0, *)
struct TauriAlarmMetadata: AlarmMetadata {}

/// AlarmKit への登録と、AlarmKit が持たない情報（タイトルなど）の保存を受け持つ。
@available(iOS 26.0, *)
actor AlarmScheduler {
  static let shared = AlarmScheduler()

  private let manager = AlarmManager.shared
  private let storeKey = "tauri_plugin_alarm_alarms"

  // 端末の暦が和暦などでも曜日と時分を同じように扱えるよう、グレゴリオ暦に固定する
  private var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    return calendar
  }

  var isAuthorized: Bool { manager.authorizationState == .authorized }
  var canAskForAuthorization: Bool { manager.authorizationState == .notDetermined }

  @discardableResult
  func requestAuthorization() async throws -> Bool {
    let description = Bundle.main.object(forInfoDictionaryKey: "NSAlarmKitUsageDescription") as? String
    guard description?.isEmpty == false else { throw AlarmError.missingUsageDescription }
    return try await manager.requestAuthorization() == .authorized
  }

  func set(_ args: SetAlarmArgs) async throws -> AlarmInfo {
    let now = Date()
    let plan = try makePlan(args, now: now, calendar: calendar)
    guard try await requestAuthorization() else { throw AlarmError.notAuthorized }

    let schedule: Alarm.Schedule
    let trigger: Date
    switch plan {
    case .once(let date):
      schedule = .fixed(date)
      trigger = date
    case .weekly(let hour, let minute, let days):
      schedule = .relative(
        .init(
          time: .init(hour: hour, minute: minute),
          repeats: .weekly(days.map { weekdays[$0] })))
      trigger =
        nextOccurrence(hour: hour, minute: minute, days: days, after: now, calendar: calendar) ?? now
    }

    let sound = resolveSound(args.soundUri)
    // 同じ ID は上書きする
    try cancel(args.id)
    _ = try await manager.schedule(
      id: alarmUUID(for: args.id),
      configuration: AlarmManager.AlarmConfiguration.alarm(
        schedule: schedule,
        attributes: AlarmAttributes<TauriAlarmMetadata>(
          presentation: AlarmPresentation(alert: makeAlert(title: args.title)),
          tintColor: .blue),
        sound: sound.map { .named($0) } ?? .default))

    let info = AlarmInfo(
      id: args.id,
      title: args.title,
      message: args.message,
      triggerAtMs: trigger.millisecondsSince1970,
      repeatIntervalMs: args.repeatIntervalMs,
      soundUri: sound == nil ? nil : args.soundUri,
      repeatDaysOfWeek: args.repeatDaysOfWeek?.isEmpty == false ? args.repeatDaysOfWeek : nil)
    var store = loadStore()
    store[args.id] = info
    saveStore(store)
    return info
  }

  func cancel(_ id: Int32) throws {
    let uuid = alarmUUID(for: id)
    if try manager.alarms.contains(where: { $0.id == uuid }) {
      try manager.cancel(id: uuid)
    }
    var store = loadStore()
    store[id] = nil
    saveStore(store)
  }

  func list() throws -> [AlarmInfo] {
    let store = loadStore()
    var current: [Int32: AlarmInfo] = [:]
    for alarm in try manager.alarms {
      guard let id = alarmId(from: alarm.id), var info = store[id] else { continue }
      // 繰り返しは、次に鳴る時刻を今のタイムゾーンで計算し直す
      if case .relative(let relative) = alarm.schedule, case .weekly(let days) = relative.repeats,
        let next = nextOccurrence(
          hour: relative.time.hour, minute: relative.time.minute,
          days: days.compactMap { weekdays.firstIndex(of: $0) },
          after: Date(), calendar: calendar)
      {
        info.triggerAtMs = next.millisecondsSince1970
      }
      current[id] = info
    }
    // 鳴り終わったアラームは AlarmKit から消えるため、こちらの記録からも消す
    saveStore(current)
    return current.values.sorted { $0.id < $1.id }
  }

  // MARK: - 表示と音

  private func makeAlert(title: String) -> AlarmPresentation.Alert {
    let title = LocalizedStringResource(stringLiteral: title)
    if #available(iOS 26.1, *) {
      return AlarmPresentation.Alert(title: title)
    }
    return AlarmPresentation.Alert(
      title: title,
      stopButton: AlarmButton(text: "停止", textColor: .white, systemImageName: "stop.circle"))
  }

  /// AlarmKit が読めるのは、アプリ本体の直下か Library/Sounds にある音声ファイルだけ。
  /// Tauri の `bundle.resources` は assets/ に入るので、Library/Sounds へコピーして使う。
  /// 見つからない場合は nil を返し、Android と同じく既定の音で鳴らす。
  private func resolveSound(_ soundUri: String?) -> String? {
    guard let soundUri, let resources = Bundle.main.resourceURL,
      let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first
    else { return nil }

    let source = resources.appendingPathComponent("assets").appendingPathComponent(soundUri)
    let name = source.lastPathComponent
    if FileManager.default.fileExists(atPath: resources.appendingPathComponent(name).path) {
      return name
    }
    let directory = library.appendingPathComponent("Sounds", isDirectory: true)
    do {
      let data = try Data(contentsOf: source)
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      try data.write(to: directory.appendingPathComponent(name), options: .atomic)
      return name
    } catch {
      return nil
    }
  }

  // MARK: - 保存

  private func loadStore() -> [Int32: AlarmInfo] {
    guard let data = UserDefaults.standard.data(forKey: storeKey) else { return [:] }
    return (try? JSONDecoder().decode([Int32: AlarmInfo].self, from: data)) ?? [:]
  }

  private func saveStore(_ store: [Int32: AlarmInfo]) {
    UserDefaults.standard.set(try? JSONEncoder().encode(store), forKey: storeKey)
  }
}

/// 添字が JS 側の曜日番号（0=日, ..., 6=土）に対応する
@available(iOS 16.0, *)
private let weekdays: [Locale.Weekday] = [
  .sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday,
]

extension Date {
  fileprivate var millisecondsSince1970: Int64 { Int64((timeIntervalSince1970 * 1000).rounded()) }
}
