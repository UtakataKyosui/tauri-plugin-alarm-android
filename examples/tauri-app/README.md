# アラームの動作確認アプリ

`tauri-plugin-alarm` を試すための最小のアプリです。ボタンは 5 つで、許可の確認、許可の要求、1 分後のアラーム、一覧、取り消しができます。

## iPhone の実機で試す

無料の Apple Account で署名したアプリから AlarmKit のアラームが鳴るかどうかも、この手順で確かめられます。必要なものは、Xcode 26 以降と Rust、pnpm が入った Mac と、iOS 26 以降の iPhone です。

1. Xcode の **Settings > Accounts** に Apple Account を追加します。
2. iPhone を Mac につなぎ、iPhone の **設定 > プライバシーとセキュリティ > デベロッパモード** をオンにします。
3. リポジトリの一番上のフォルダで、次を順に実行します。

   ```sh
   rustup target add aarch64-apple-ios
   pnpm install
   cd examples/tauri-app
   pnpm install
   pnpm tauri ios init
   pnpm tauri ios dev --open --host
   ```

4. 開いた Xcode で `tauri-app_iOS` ターゲットの **Signing & Capabilities** を開き、**Team** に自分の名前（Personal Team）を選びます。
5. 実行先に自分の iPhone を選び、実行ボタンを押します。ターミナルは開いたままにします。
6. 「信頼されていないデベロッパ」と出たら、iPhone の **設定 > 一般 > VPN とデバイス管理** で自分の Apple Account を信頼し、もう一度実行します。
7. アプリで **1 分後に鳴らす** を押し、許可を求められたら許可します。そのまま iPhone を消音モードにして画面をロックし、1 分待ちます。

鳴れば、その署名でも AlarmKit を使えます。鳴らないときは、画面の下に出た `エラー:` の行を控えてください。

`Bundle Identifier` がほかの人と重なると言われたら、`src-tauri/tauri.conf.json` の `identifier` を変えて、`pnpm tauri ios init` からやり直します。
