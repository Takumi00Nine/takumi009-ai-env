---
date: 2026-07-05
updated: 2026-11-20
tags: [preference, cmux, notifications]
project: meta
related:
  - "[[Decisions/2026-08-05-cmux-notify-leader-call-only]]"
  - "[[Decisions/2026-07-05-cmux-notifications-actionable-only]]"
  - "[[Knowledge/cmux-cli]]"
  - "[[Knowledge/cmux-cli-reference]]"
  - "[[Decisions/2026-09-23-away-declaration-call-mode]]"
aliases:
  - "agentIdleReminder"
  - "📣で呼ぶ"
  - "通知はリーダー呼び出しのみ"
---

> [!warning] 廃止（2026-11-20 本人）
> cmux と macOS の通知はやめた。本人への知らせはマックリーダー（Claude アプリ上の会話）からだけ。口の台帳の届け先は空。📣 の発行・報告終了の 📣 は不要。理由と影響＝[[Decisions/2026-11-20-stop-cmux-and-macos-notifications]]。以下は履歴として残す。

# cmux 通知の運用（SSOT）

**方針: 通知の効果（音・バナー・未読リング・ペインフラッシュ）は「リーダーが本人を呼ぶとき」だけ**（2026-08-05 更新。理由＝[[Decisions/2026-08-05-cmux-notify-leader-call-only]]）。それ以外の通知はサイドバー履歴に記録されるのみで、画面・音には一切出ない。

## リーダーの呼び出し運用（必須）
- 本人の判断・レビュー・応答が必要になったら、リーダーは **口を呼ぶ＝`~/Workspace/Tools/takumi009-ai-env/notify/executor/notify.sh call ask "📣 <用件>" "<補足>"` を明示発行**する（口が cmux へ届ける。タイトル先頭の📣がフィルタの通行証。`cmux notify` を直接呼ばない＝届け先は口の台帳が決める）。
- AI 側の自動通知は鳴らない前提なので、**📣を出さない限り本人には届かない**。呼び忘れはリーダーの失点。
- **在席・離席の切替（2026-09-23 本人裁定）**＝在席中は 📣 を出さない。本人が「離席します」と宣言したら、以後リーダーは要判断・本人操作の依頼（🔸要確認・`!` 実行依頼）を出す応答で**必ず 📣 を発行**する。帰還の宣言は不要＝本人の次の入力で在席扱いに戻す（取次の繰り返し発話も止まる）。判定は宣言だけ（在席の自動検知は無い）。理由＝[[Decisions/2026-09-23-away-declaration-call-mode]]。
- **切り離したプロジェクトリーダー（親）の報告終了は在席中も必ず 📣（三段の体制）**＝親が報告して実行を終えるときは、在席・離席にかかわらず、要約と判断待ちを保存してから既存の口で必ず 📣 を発行し、案件・報告先・終了理由を知らせる。本人がマックリーダーの応答を見ている前提がないため、在席中の省略の対象にしない。通知だけでマックリーダーのターンが始まるとは扱わず、回収は終了値と最終報告を確かめてから行う。通知に失敗しても判断待ちは記録から回収する。マックリーダー自身の在席・離席の扱いは上のまま（[[Decisions/2026-11-03-three-tier-team-stage1]]）。

## 現在の設定（実行時に `~/.config/cmux/cmux.json` として展開・ファイル管理）
- `notifications.hooks[0]` id=`sound-only-leader-call` — jq で「タイトルが📣始まり以外」の通知の `sound/desktop/markUnread/paneFlash` を false 化（record は残す）。hook 失敗時は既定挙動にフォールバック。
- `automation.claudeCodeIntegration: true` — Claude 統合通知 ON
- `automation.suppressSubagentNotifications: true` — ワーカー（子エージェント）の通知は抑制
- `notifications.agentTurnComplete: "never"` — 毎ターンの完了通知はオフ
- `notifications.agentPermissionPrompt: true` / `agentIdleReminder: true` — 発生はする（履歴用）が、上記 hook により無音・非表示。

## Codex の通知
- **Codex アプリ自身の通知（`notify`）は残す**（本人決定 2026-11-01）: Codex アプリ（Computer Use）が `~/.codex/config.toml` に書き込む設定で、cmux の通知とは別経路。ひな形（team/connect/codex/config.toml）には書かず、install-main はアプリ管理キーとして既存の値を保持する（[[Knowledge/codex-desktop-rewrites-config-toml]]）。

## 運用上の前提・注意
- **表示中ワークスペースの通知バナーは自動取り下げ**（default のレガシー挙動）。通知の発火テストはフォーカスを外して行う。
- リーダーにフックイベントが届くには **claude-teams 起動時の `--settings` 注入が必須**（`cct` か entry.sh 経由で起動する。手打ち `cmux claude-teams` 素起動は通知が出ない）＝[[Knowledge/cmux-cli]] ⑦。
- 設定変更は cmux.json 編集＋`cmux reload-config`。
