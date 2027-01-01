import Foundation
import Tauri
import UIKit

class AlarmPlugin: Plugin {
  @objc public func setAlarm(_ invoke: Invoke) throws {
    guard #available(iOS 26.0, *) else { return invoke.reject(AlarmError.unsupportedOS) }
    let args = try invoke.parseArgs(SetAlarmArgs.self)
    run(invoke) { invoke.resolve(try await AlarmScheduler.shared.set(args)) }
  }

  @objc public func cancelAlarm(_ invoke: Invoke) throws {
    // iOS 26 未満では登録できないので、取り消すものもない
    guard #available(iOS 26.0, *) else { return invoke.resolve() }
    let args = try invoke.parseArgs(CancelAlarmArgs.self)
    run(invoke) {
      try await AlarmScheduler.shared.cancel(args.id)
      invoke.resolve()
    }
  }

  @objc public func listAlarms(_ invoke: Invoke) {
    guard #available(iOS 26.0, *) else { return invoke.resolve(ListAlarmsResponse(alarms: [])) }
    run(invoke) {
      invoke.resolve(ListAlarmsResponse(alarms: try await AlarmScheduler.shared.list()))
    }
  }

  @objc public func checkExactAlarmPermission(_ invoke: Invoke) {
    guard #available(iOS 26.0, *) else {
      return invoke.resolve(CheckPermissionResponse(canScheduleExactAlarms: false))
    }
    run(invoke) {
      invoke.resolve(
        CheckPermissionResponse(canScheduleExactAlarms: await AlarmScheduler.shared.isAuthorized))
    }
  }

  /// まだ許可を聞いていなければ許可を求め、聞いたあとなら設定アプリを開く
  @objc public func openExactAlarmSettings(_ invoke: Invoke) {
    guard #available(iOS 26.0, *) else { return invoke.reject(AlarmError.unsupportedOS) }
    run(invoke) {
      if await AlarmScheduler.shared.canAskForAuthorization {
        try await AlarmScheduler.shared.requestAuthorization()
      } else {
        await MainActor.run {
          UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!)
        }
      }
      invoke.resolve()
    }
  }

  private func run(_ invoke: Invoke, _ body: @escaping () async throws -> Void) {
    Task {
      do {
        try await body()
      } catch let error as AlarmError {
        invoke.reject(error)
      } catch {
        invoke.reject("アラームの操作に失敗しました: \(error)")
      }
    }
  }
}

extension Invoke {
  fileprivate func reject(_ error: AlarmError) {
    reject(error.localizedDescription, code: error.code)
  }
}

@_cdecl("init_plugin_alarm")
func initPlugin() -> Plugin {
  AlarmPlugin()
}
