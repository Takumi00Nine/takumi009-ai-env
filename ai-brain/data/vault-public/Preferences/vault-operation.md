---
date: 2026-06-21
updated: 2026-12-26
tags: [preference, meta, external-brain, routing]
project: external-brain
aliases:
  - "外部脳運用チートシート"
  - "public執筆の掟"
---
# 外部脳 運用チートシート（起動必読・ルーティング表）
外部脳は、すべての AI が共通の1つの脳を使い、セッションやツールが替わっても続けられるようにする。目的・意味・仕組みの正本＝[[Knowledge/external-brain-guide]]（理由＝[[Decisions/2026-11-02-external-brain-three-stage-ladder]]）。public 公開＝リンク先が読めなくても単体でルールとして完結するよう書く。
## どのフォルダに何を書くか
- **Fragments/**＝日々の作業の断片（append-only・日次）。応答前にその場で短く追記。時機・昇格の印＝[[Preferences/fragments-workflow]]。
- **Knowledge/**＝情報・知識（事実・起きたこと・調べて分かったこと・教訓・仕組みの説明）を書く。
- **Decisions/**＝本人の判断（本人がなぜそう判断したか。好み・信条・価値観による判断の理由）を書く。
- **Projects/**＝案件の概要・進め方の約束・今の状態と次の一手を書く。
- **Preferences/**＝規則を書く（public）。
- **Personal/**＝個人情報・個人の事実を書く。
- **Blogs/**・**Explorations/**＝外部脳の対象外（人間向け）。外部脳の6フォルダは AI 向けで、トークン効率を優先する。
- 規則の理由も上の基準で分ける（情報・知識＝Knowledge／本人の判断＝Decisions。両方を含むなら分けて書き、相互にリンクする）。発言の形ではなく理由の中身で決め、置き場を書くときはこの基準を必ず添える（[[Decisions/2026-11-02-external-brain-three-stage-ladder]]・[[Knowledge/rule-reason-placement-criterion]]）。
## 3段で上げる・規則を作る／変える
- **Fragments → Knowledge → Preferences**。教訓が分かったら本人の指示を待たず Knowledge へ上げる（[[Preferences/fragments-workflow]]）。ミス由来の規則は必ず Knowledge の教訓を通る。規則の作成・変更、機ごとに書ける範囲、public 執筆の掟は、マックリーダーだけが行う＝[[Preferences/mac-leader]] §4〜§6（[[Decisions/2026-11-02-external-brain-three-stage-ladder]]）。
- 決まったことは、理由のノートに書いただけで終わりにしない。同じ回のうちに、作業のときに読まれる場所（案件ノートの「進め方の約束」・案件の `docs/requirements.md`・手順のノート・スキル）にも書き、両方そろって完了とする（[[Decisions/2026-11-16-decision-also-to-working-notes]]）。
## SSOT の役割分担（ドリフト防止）
- 同じルールは SSOT 1つ＋他はリンクのみ。旧方針は `deprecated YYYY-MM-DD` で現行より下に隔離。
- **部品追加の掟**: 実行部品（スクリプト・フック・LaunchAgent）を追加するときは、対応する Decision に**分類（A=常時/B=定期/C=手動）・テスト増分・廃止条件**を書く。「登録」（設定ファイル）と「実体の配置」（インストール処理）の両方を突合してから完了とし、schema・設定のキーやスロットを増減する時は参照側と必ずセットで直す。
## ファイル命名規則
- 名前＝Fragments は `YYYY-MM/YYYY-MM-DD.md`、Decisions は `YYYY-MM-DD-topic.md`、Knowledge は `topic-subtopic.md`、ほかは `名前.md`。細かい例と、外部脳を新しく作るときの手順＝[[Knowledge/external-brain-guide]]「書式と命名」「初期セットアップ」。
- **例外**: 各フォルダの `README.md` は索引・役割説明用として許可する（命名規則の対象外）。
- ファイル名は英語kebab-case、ノート見出し（H1）は日本語可（検索性と可読性の両立）。`project:` フィールドはファイル名と揃える。
## 書き方の鉄則
- 該当が出たら**リーダーがその場で自分で書く**（新規ノート・Preferences の編集・複数ノートの整合まで、軽重・モード・呼び出し経路によらない）。**ワーカーは Vault（人間向けの Blogs/・Explorations/ を含む）へ書かず**、記録候補を最終報告の「Vault記録候補:」で申告する。書き込みを止める仕組みは追加しない。Read/Write/Edit/Grep で直接操作し（obsidian-mcp 不使用）、読み書きは本人へ明示報告する（定常メンテ＝Fragments 昇格・棚卸し対処は個別報告不要）。
- **三段の体制での書き手の範囲**＝[[Preferences/mode-team]]「記録の書き手」。
- **共有フォルダの書き方**（リーダーが同時に複数いても消さない）: `Fragments/` の日次ファイルは末尾への追記で書き、ファイル全体を読み込んで書き戻さない。既存の行を書き換えるとき（昇格の印など）は書く直前に読み直す。`Preferences/`・`Knowledge/`・`Decisions/`・`Personal/` の既存ノートを書き換えるときは、書く直前に読み直してから書く。`Projects/` は担当リーダーが書く（[[Decisions/2026-10-31-shared-folder-write-rule]]）。
- フロントマター必須（date/tags/project）・本文編集で `updated` 更新。wiki link はフォルダ付き `[[Folder/note]]`・関連ノートは**相互に**リンク。長くなったら分割（目安8,000字・Decisions は対象外）＝詳細を別ノートへ分離し相互リンク。
- aliases は任意。既存の aliases は残す。教訓・本人の判断の「効く場面」は [[Preferences/note-templates]] に従って書く。外部情報系は `review_by:`（任意）（[[Decisions/2026-11-02-external-brain-three-stage-ladder]]・[[Decisions/2026-11-02-use-decisions-recall-and-rule-change]]）。
## 綻びの扱い
- 起動時のヘルス警告と、案件の `status` の扱い＝[[Preferences/mac-leader]] §7。
- **綻びは読み時に直す**: 鮮度（`review_by` 超過・古い外部可変情報＝一次情報で再確認→`updated` 引き直し。内部の決定ノートは対象外）／リンク切れ（張り直す or 除去）。直せないなら「Vault記録候補:」で応答に明示する。⚠️ **サブ機で Preferences 発のリンク先が無いのは常態**＝リンク切れに数えず、作成・修正・提案・報告のいずれもしない（メイン機では直す）。他フォルダ発のリンク切れはどの機でも直す。
- **撤回・白紙化バナー**: 失効ノート（Decisions 含む）は冒頭に「⚠️白紙化済み/撤回済み（日付＋出典）」バナー（本文は書き換えない）。**バナー付きノートを新文脈の材料に使わない**（再採用は本人の明示指示のみ）。
- **撤去済みシステムの退役**: 撤去したら関連 Knowledge ノートを想起から退役させる＝aliases・review_by を除去し `retired: true`＋冒頭に退役バナー（本文は温存）。判定は読み時・棚卸し時に個別（ルールの根拠ノートは対象外）。
