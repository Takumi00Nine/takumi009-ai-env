---
date: 2026-06-21
updated: 2026-12-26
tags: [preference, meta, external-brain, routing]
project: external-brain
aliases:
  - "外部脳運用チートシート"
  - "public執筆の掟"
---
# 外部脳 運用チートシート
外部脳は、すべての AI が共通の1つの脳を使い、セッションやツールが替わっても続けられるようにする。目的・意味・仕組みの正本＝[[Knowledge/external-brain-guide]]（理由＝[[Decisions/2026-11-02-external-brain-three-stage-ladder]]）。public 公開＝リンク先が読めなくても単体でルールとして完結するよう書く。
## どのフォルダに何を書くか
- **Fragments/**＝日々の作業の断片（append-only・日次）。応答前にその場で短く追記する（[[Preferences/fragments-workflow]]）。
- **Knowledge/**＝情報・知識（事実・起きたこと・調べて分かったこと・教訓・仕組みの説明）。
- **Decisions/**＝本人の判断（なぜそう判断したか。好み・信条・価値観による理由）。
- **Projects/**＝案件の概要・進め方の約束・今の状態と次の一手。
- **Preferences/**＝規則（public）。**Personal/**＝個人情報・個人の事実。
- **Blogs/**・**Explorations/**＝外部脳の対象外（人間向け）。ほかの6フォルダは AI 向けで、トークン効率を優先する。
- 規則の理由も上の基準で分ける（両方を含むなら分けて書き、相互にリンクする）。発言の形ではなく理由の中身で決め、置き場を書くときはこの基準を必ず添える（[[Decisions/2026-11-02-external-brain-three-stage-ladder]]・[[Knowledge/rule-reason-placement-criterion]]）。
## 3段で上げる
- **Fragments → Knowledge → Preferences**。教訓が分かったら本人の指示を待たず Knowledge へ上げる（[[Preferences/fragments-workflow]]）。ミス由来の規則は必ず Knowledge の教訓を通る。規則の作成・変更と public 執筆は、マックリーダーだけが行う＝[[Preferences/mac-leader]] §4〜§6。
- 決まったことは、理由のノートだけで終わりにせず、同じ回のうちに作業のときに読まれる場所（案件ノートの「進め方の約束」・案件の `docs/requirements.md`・手順のノート・スキル）にも書く（[[Decisions/2026-11-16-decision-also-to-working-notes]]）。
## 部品を足すとき
- 実行部品（スクリプト・フック・LaunchAgent）を足すときは、対応する Decision に**分類（A=常時/B=定期/C=手動）・テスト増分・廃止条件**を書く。「登録」（設定ファイル）と「実体の配置」（インストール処理）の両方を突合してから完了とし、schema・設定のキーやスロットの増減は参照側と必ずセットで直す。
## ファイル命名規則
- Fragments＝`YYYY-MM/YYYY-MM-DD.md`、Decisions＝`YYYY-MM-DD-topic.md`、Knowledge＝`topic-subtopic.md`、ほか＝`名前.md`（英語 kebab-case。`README.md` は例外）。見出し（H1）は日本語可。`project:` はファイル名と揃える。例と、外部脳を新しく作る手順＝[[Knowledge/external-brain-guide]]「書式と命名」「初期セットアップ」。
## 書き方の鉄則
- **リーダーがその場で自分で書く**（Preferences の編集・複数ノートの整合まで、軽重・モード・呼び出し経路によらない。書き込みを止める仕組みは足さない）。**ワーカーは Vault（Blogs/・Explorations/ を含む）へ書かず**、最終報告の「Vault記録候補:」で申告する。三段の体制での範囲＝[[Preferences/mode-team]]「記録の書き手」。Read/Write/Edit/Grep で直接操作し（obsidian-mcp 不使用）、読み書きは本人へ明示報告する（定常メンテ＝Fragments 昇格・棚卸し対処は不要）。
- **同時に書いても消さない**: `Fragments/` の日次は末尾への追記だけ（全体を読み込んで書き戻さない）。既存の行や、`Preferences/`・`Knowledge/`・`Decisions/`・`Personal/` の既存ノートは、書く直前に読み直してから書く。`Projects/` は担当リーダーが書く（[[Decisions/2026-10-31-shared-folder-write-rule]]）。
- フロントマター必須（date/tags/project）・本文編集で `updated` 更新。wiki link はフォルダ付き `[[Folder/note]]`・関連ノートは**相互に**。長くなったら分割（目安8,000字・Decisions は対象外）。教訓・判断の「単語」「効く場面」＝[[Preferences/note-templates]]。外部情報系は `review_by:`（任意）（[[Decisions/2026-11-02-use-decisions-recall-and-rule-change]]）。
## 綻びの扱い（起動時のヘルス警告・案件の `status`＝[[Preferences/mac-leader]] §7）
- **綻びは読み時に直す**: 鮮度（`review_by` 超過・古い外部情報＝一次情報で再確認→`updated` 引き直し。内部の決定ノートは対象外）／リンク切れ（張り直す or 除去）。直せないなら「Vault記録候補:」で応答に書く。⚠️ **サブ機で Preferences 発のリンク先が無いのは常態**＝数えず、作成・修正・提案・報告もしない（メイン機と、他フォルダ発は直す）。
- **撤回・白紙化バナー**: 失効ノート（Decisions 含む）は冒頭に「⚠️白紙化済み/撤回済み（日付＋出典）」（本文は書き換えない）。**バナー付きノートを新文脈の材料に使わない**（再採用は本人の明示指示のみ）。
- **撤去済みシステムの退役**: 関連 Knowledge ノートは aliases・review_by を除去し `retired: true`＋冒頭に退役バナー（本文は温存）。判定は読み時・棚卸し時に個別（ルールの根拠ノートは対象外）。
