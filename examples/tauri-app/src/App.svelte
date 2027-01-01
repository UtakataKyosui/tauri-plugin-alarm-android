<script>
  import {
    cancelAlarm,
    checkExactAlarmPermission,
    listAlarms,
    openExactAlarmSettings,
    setAlarm,
  } from 'tauri-plugin-alarm-api'

  const ALARM_ID = 1
  let log = $state([])

  async function run(label, action) {
    let result
    try {
      result = JSON.stringify((await action()) ?? 'OK')
    } catch (error) {
      result = `エラー: ${error}`
    }
    log = [`${new Date().toLocaleTimeString()} ${label}: ${result}`, ...log]
  }

  const setOneMinuteAlarm = () =>
    setAlarm({
      id: ALARM_ID,
      title: 'テストアラーム',
      message: '1 分が経過しました',
      triggerAtMs: Date.now() + 60_000,
    })
</script>

<main class="container">
  <h1>Alarm Plugin</h1>

  <div class="actions">
    <button onclick={() => run('許可の状態', checkExactAlarmPermission)}>許可の状態</button>
    <button onclick={() => run('許可を求める', openExactAlarmSettings)}>許可を求める</button>
    <button onclick={() => run('1 分後に鳴らす', setOneMinuteAlarm)}>1 分後に鳴らす</button>
    <button onclick={() => run('一覧', listAlarms)}>一覧</button>
    <button onclick={() => run('取り消す', () => cancelAlarm(ALARM_ID))}>取り消す</button>
  </div>

  <ul>
    {#each log as line}
      <li>{line}</li>
    {/each}
  </ul>
</main>

<style>
  .actions {
    display: grid;
    gap: 0.75rem;
  }

  ul {
    padding-left: 1rem;
    text-align: left;
    overflow-wrap: anywhere;
  }
</style>
