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
> 軽量モードの間だけ従う。モードの違いと選び方は [[Preferences/mac-leader]] §2。
## 開幕1行
🧭 現在＝軽量モード（実装者と検証職を置き、適用工程ごとに1巡で回します）。他のモード＝単独／チーム。切り替えたいときは言ってください
## 進め方
- 要件定義と設計はリーダーが行い、テスト（test-writer）と実装は委任する。
- 初心者が画面操作で進める手順書を作る前に、[[Preferences/coding-doc-style]] §8 を読む（実装に委任せず、本人の操作をリーダーが書き起こす）。
## 検証の回し方
- 巡数＝工程ごとに1巡ちょうど。再レビューはしない。
- 指摘の修正後（BLOCKING を含む）は、リーダーが反映を確認し、test-runner の結果と突き合わせる。
