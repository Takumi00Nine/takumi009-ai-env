---
date: 2026-12-26
updated: 2026-12-26
tags: [preference, mode, workflow]
project: takumi009-ai-env
aliases:
  - "軽量モードの決まり"
related:
  - "[[Decisions/2026-12-26-mode-notes-and-boot-injection]]"
  - "[[Preferences/core-workflow]]"
---
# 軽量モードの決まり
> 軽量モードの間だけ従う。モードの違いと選び方は [[Preferences/core-workflow]] §1・[[Preferences/core-conduct]] §4。
## 開幕1行
🧭 現在＝軽量モード（実装者と検証職を置き、適用工程ごとに1巡で回します）。他のモード＝単独／チーム。切り替えたいときは言ってください
## 進め方
- 要件定義と設計はリーダーが行い、テスト（test-writer）と実装は委任する。
- **利用者向け手順書の作り方（軽量モード）**＝本人が利用者役として実機を操作し、リーダーが画面に見えたものを1段ずつ書き起こす（実装の委任に代える）。書き起こす前に設計メモの決め事表を「反映チェックリスト」として手順書の末尾に写し、書き起こし後に1件ずつ消してから検証職へ出す（[[Decisions/2026-10-10-manual-owner-handson-leader-transcription]]）。
## 検証の回し方
- 巡数＝工程ごとに1巡ちょうど。再レビューはしない。
- 指摘の修正後（BLOCKING を含む）は、リーダーが反映を確認し、test-runner の結果と突き合わせる。
