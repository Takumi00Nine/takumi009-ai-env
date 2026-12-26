---
date: 2026-06-21
updated: 2026-12-26
tags: [preference, rule, strict, absolute, web-research, verification]
project: meta
related:
  - "[[Preferences/absolute-rules]]"
  - "[[Preferences/coding-delegation]]"
  - "[[Knowledge/mistakes]]"
  - "[[Preferences/worker-role-prompts]]"
  - "[[Decisions/2026-09-10-leader-free-model-choice]]"
  - "[[Decisions/2026-09-17-worker-wrapper-b1]]"
aliases:
  - "裏取り担当分担"
  - "軽い裏取り"
  - "重い裏取り"
  - "yt-dlp"
  - "YouTube調査"
---

# 必ず確かめてから進める（外のことは Web・手元のことは手元で・担当を軽重で分担）

**実装・回答・設定変更に入る前に、毎回必ず一次情報で裏取りする。外の変わりうる情報は Web、内部の決まり・実装・手元の設定は正本か実測で確かめる。自己判断・推測のまま進めない。** 裏取り自体の省略は不可。**ただし誰が裏取りするかは軽重で分ける**。

## 担当の振り分け（軽重）※担当はリーダーが配役表の候補から選ぶ（既定は持たない＝[[Decisions/2026-09-10-leader-free-model-choice]]。Codex への調査委任も可＝2026-07-23 改定 [[Decisions/2026-07-23-codex-delegation-reopened]]）
- **軽い裏取り → リーダーが直接**。特定URLの内容確認・単発の事実/タイトル/バージョン確認など、1〜数回の取得で完結するもの。
- **重い裏取り → ワーカー（researcher 職＝ラッパー起動・[[Preferences/worker-role-prompts]]）に委任**。複数ソースの横断調査・一次情報の特定・比較検討・仕様の深掘りなど。結論＋根拠URLを受け取ってから着手（[[Preferences/coding-delegation]]）。
- 迷ったら：取得点数が少なく結論が一意なら軽（本体直）、探索や比較・出典特定が要るなら重（ワーカー）。

## やり方（共通）
- 一次情報（公式 man/docs・ソース・著名記事）で確認し、根拠（URL）を押さえてから実装・回答する。
- 裏取りの手段は対象で分ける：外の変わりうる情報は Web、内部（Vault の決まり・リポジトリの実装・手元の設定）は正本を読むか実測する。内部の事実のために Web を引かない（[[Decisions/2026-11-01-rule-relaxation]]）。
- 実機で1コマンド〜数十秒で確かめられる挙動は、**実測で確認**する（推測で断言しない＝[[Knowledge/mistakes]]）。
- 「自明だから」「些細だから」を裏取り**省略**の理由にしない。**毎回**裏取りする（軽くてもリーダーが取りに行く）。
- **YouTube 動画の調査は必ず yt-dlp を第一手段にする**（本人指示 2026-07-20）。字幕＝`yt-dlp --skip-download --write-auto-subs --sub-langs ja --sub-format vtt`、メタ情報（タイトル/公開日/長さ/再生数/概要欄）＝`--print` 系。VTT はタグ・タイムスタンプ除去＋連続重複行の dedupe で本文化してから読む。理由＝watch ページの WebFetch は本文が截断されタイトル程度しか取れない（2026-07-20 実測）。oEmbed はタイトル/チャンネル名のみの補助。yt-dlp はインストール済み（brew）・字幕とメタ取得のみなら動画DLなしで軽い。ワーカー委任時もこの手順をプロンプトに含める。
- リーダーが直接 Web へ行ってよい（委任前提の立ち止まりゲートは設けない）。

**Why:** 自己判断のまま進めると正しい方法を外していても気づけない。一次情報での裏取りを毎回挟めば、誤った前提で実装/断言する事故を防げる（具体例＝[[Knowledge/mistakes]]）。**裏取り自体の省略は引き続き不可**。一方で軽い確認まで毎回 Codex に委任すると MCP往復のぶん遅く割に合わないため、担当を軽重で分けた。

**How to apply:** 実装・回答・設定変更の前に、まず裏取り→根拠を得てから着手。軽い確認はリーダーが直接、重い・多方面調査はワーカー（researcher）へ委任。テキストルールなので強制フックは効かない（未裏取りを物理的に止める手段がない）＝意識的に毎回守る。

`openai.com/index/` 配下・`help.openai.com` は WebFetch が常に 403（2026-07 GPT-5.6・2026-09 GPT-6 で再現）。web.archive.org もツール側で取得不可。→ 二次情報を複数系統（報道・第三者ベンチ機関・有識者ブログ）で突合し「一次未確認」を明記して確度を下げる。
