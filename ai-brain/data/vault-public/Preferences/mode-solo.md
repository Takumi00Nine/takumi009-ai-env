---
date: 2026-12-26
updated: 2026-12-26
tags: [preference, mode, workflow]
project: takumi009-ai-env
aliases:
  - "単独モードの決まり"
related:
  - "[[Decisions/2026-12-26-mode-notes-and-boot-injection]]"
  - "[[Preferences/core-workflow]]"
---
# 単独モードの決まり
> 単独モードの間だけ従う。モードの違いと選び方は [[Preferences/core-workflow]] §1・[[Preferences/core-conduct]] §4。
## 開幕1行
🧭 現在＝単独モード（リーダーが全工程を自分で行います。第三者検証はありません）。他のモード＝軽量／チーム。切り替えたいときは言ってください
## 進め方
- リーダーが全工程（要件定義・設計・テスト・実装）を自分で行う。test-writer も検証職も立てず、確認はリーダーが行う。
- 単独モードで許可パス外を直接編集するときは、単独モードであること自体が「妥当な理由」＝理由を応答で明示してから直接作業宣言マーカーを touch する。Vault の AI 向け6フォルダはマーカー不要＝リーダーが直筆する（掟は `vault-operation`）。
