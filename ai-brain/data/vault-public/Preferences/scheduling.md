---
date: 2026-06-14
updated: 2026-12-26
tags: [preference, scheduling, cron]
project: meta
related:
  - "[[Projects/news-report-automation]]"
  - "[[Decisions/2026-09-08-usage-fetcher-migration]]"
aliases:
  - "CronCreate"
  - "スケジュール実行ルール"
  - "スケジュール登録"
  - "定期実行"
---

# スケジュール実行ルール
Claude Code のとき：時間指定タスクの使い分け。「何が動いている必要があるか」で選ぶ（公式の説明で 2026-12-26 に確認）。

| 動かし方 | 動く条件 | 手元のファイル | 最短の間隔 | 使う場面 |
|---|---|---|---|---|
| クラウドの定期実行（`/schedule`・旧名ルーティン） | PC が落ちていても動く | 読めない | 1時間 | PC を切っても動かしたい繰り返し。1回だけの予約もできる |
| デスクトップアプリの定期実行 | アプリが開いていて PC が起きている | 読める | 1分（画面から作ると1時間） | 手元のファイルを使い、Claude に考えさせる繰り返し |
| 会話の中の予約（CronCreate・`/loop`） | その会話が開いている | 読める | 1分 | 作業中の見張り・1回だけの予約 |
| LaunchAgent | PC が起きている | 読める | 自由 | AI を使わない、または環境の一部として決まった処理 |

- LaunchAgent の実例・注意（[[Knowledge/launchagent-vs-cron-keychain]]。実例＝[[Decisions/2026-07-05-vault-inventory-automation]]・[[Knowledge/claude-codex-usage]]・`com.takumi009.usage-fetch`（毎分・使用率取得。切替は `install-usage-fetch.sh`・サブ機は本人が直接実行＝[[Decisions/2026-09-08-usage-fetcher-migration]]））
## クラウドの定期実行
- 登録は `/schedule` か `RemoteTrigger`。Web で頻度を選ぶときは手元の時刻、cron の式だけで書くときは **UTC**。ちょうどの時刻は数分遅れうるので、9:07 のように少しずらす。
- **コネクタ（Notion など）は使える**。つないであるものが最初から全部入り、書き込みもできるので、要らないものは外す（[[Knowledge/cloud-routines-use-connectors-not-local-allow]]）。
- 手元だけに入れた MCP は使えない。コネクタとして登録するか、リポジトリの `.mcp.json` に書く。
- 削除は管理画面のメニューから行う（ https://claude.ai/code/routines ）。
## 会話の中の予約
- 会話を閉じる・PC が落ちると動かない。同じ会話を再開すると、期限内の予約は戻る。
- 繰り返しは30日で消える（Claude Code 2.1.330 より前は7日）。
