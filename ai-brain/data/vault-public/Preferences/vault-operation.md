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
- 規則の理由も上のフォルダの基準で書き分ける。情報・知識と本人の判断の両方を含む理由は各部分をそれぞれに書いて相互にリンクする。発言の形ではなく理由の中身で決める（[[Decisions/2026-11-02-external-brain-three-stage-ladder]]）。
- 理由の置き場を書くときは、上のフォルダの分類基準を必ず添える。同じノート内ではこの節への参照にする（[[Knowledge/rule-reason-placement-criterion]]）。
## 3段で上げる・規則を作る／変える
- 規則の作成・変更と、機ごとに書ける範囲・public 執筆の掟は、マックリーダーだけが行う＝[[Preferences/mac-leader]] §4〜§6。
- **Fragments → Knowledge → Preferences**。教訓が分かったら本人の指示を待たず上げる（[[Preferences/fragments-workflow]]）。ミス由来の規則は必ず Knowledge の教訓を通り、決まりにする提案は自分から出さず、本人に聞かれたときか指摘を受けたときだけ出す（[[Decisions/2026-12-26-no-rule-proposals-from-ai]]・[[Decisions/2026-11-02-external-brain-three-stage-ladder]]）。
- 決まったことは、理由のノートに書いただけで終わりにしない。同じ回のうちに、作業のときに読まれる場所（案件の進め方なら案件ノートの「進め方の約束」、作るものなら案件のフォルダの `docs/requirements.md`、手順のノート・スキル）にも書き、両方そろって完了とする（[[Decisions/2026-11-16-decision-also-to-working-notes]]）。
## SSOT の役割分担（ドリフト防止）
- 現行値の書き先は本ノート「どのフォルダに何を書くか」、規則の作成・変更は [[Preferences/mac-leader]] §4 に従う。
- 同じルールは SSOT 1つ＋他はリンクのみ。旧方針は `deprecated YYYY-MM-DD` で現行より下に隔離。
- **部品追加の掟**: 実行部品（スクリプト・フック・LaunchAgent）を追加するときは、対応する Decision に**分類（A=常時/B=定期/C=手動）・テスト増分・廃止条件**を書く。
- **案件ノートと作業の一覧（`docs/tasks.md`）**: 書式と工程完了時の更新は [[Preferences/project-tasks-format]]、`status` を決める権限は[[Preferences/mac-leader]]「停滞による状態判断は本人の領域」を参照する。
## 初期セットアップ
初回のセットアップは本人の依頼時に行う。通常会話でフォルダを作り直さない。機ごとの構成と配布＝[[Preferences/core-workflow#4. 記録（外部脳）]]、作業場所＝[[Preferences/file-placement]]。
## ファイル命名規則
- Fragments: `YYYY-MM/YYYY-MM-DD.md`（日次・`YYYY-MM` フォルダで分割）
- Knowledge: `topic-subtopic.md`（例: `nextjs-auth-cookie.md`）
- Decisions: `YYYY-MM-DD-topic.md`（例: `2026-05-16-database-choice.md`）
- Preferences: `category.md`（例: `coding-style.md`）
- Projects: `project-name.md`
- **例外**: 各フォルダの `README.md` は索引・役割説明用として許可する（命名規則の対象外）。
- ファイル名は英語kebab-case、ノート見出し（H1）は日本語可（検索性と可読性の両立）。`project:` フィールドはファイル名と揃える。
## 書き方の鉄則
- 該当が出たら**リーダーがその場で自分で書く**。既存ノートへの追記・状態記号・frontmatter・置換から、新規ノート・Preferences の編集・本文の書き換え・複数ノートの整合まで、軽重に関係なくリーダーが内容を決定して直接書く。**ワーカーは Vault（人間向け領域の Blogs/・Explorations/ を含む）へ書かず**、記録候補を最終報告の「Vault記録候補:」で申告する。この役割の決まりはモード・呼び出し経路によらず守り、書き込みを止める仕組みは追加しない。
- **三段の体制での書き手の範囲**＝[[Preferences/mode-team]]「記録の書き手」。
- **続きに必要なことはツールの中にだけ置かない**: 続きの作業に必要な知識・決定・状態は、外部脳か案件のファイルに書く。ツール内蔵の記憶・会話の履歴は残っていてよく使ってもよいが、そこにだけ置かない（リーダーが替わっても、新しいセッションでも続けられるように）。ツールが自動で記憶を書き足す機能は切っておく（[[Decisions/2026-10-31-memory-not-only-in-tools]]）。
- **共有フォルダの書き方**（リーダーが同時に複数いても消さない）: `Fragments/` の日次ファイルは末尾への追記で書き、ファイル全体を読み込んで書き戻さない。既存の行を書き換えるとき（昇格の印など）は書く直前に読み直す。`Preferences/`・`Knowledge/`・`Decisions/`・`Personal/` の既存ノートを書き換えるときは、書く直前に読み直してから書く。`Projects/` は担当リーダーが書く（[[Decisions/2026-10-31-shared-folder-write-rule]]）。
- 長くなったら分割（目安8,000字・Decisions は対象外）＝詳細を別ノートへ分離し相互リンク。
- フロントマター必須（date/tags/project）・本文編集で `updated` 更新。wiki link はフォルダ付き `[[Folder/note]]`・関連ノートは**相互に**リンク。
- aliases は任意。既存の aliases は残す。教訓・本人の判断の「効く場面」は [[Preferences/note-templates]] に従って書く。外部情報系は `review_by:`（任意）（[[Decisions/2026-11-02-external-brain-three-stage-ladder]]・[[Decisions/2026-11-02-use-decisions-recall-and-rule-change]]）。
- Read/Write/Edit/Grep で直接操作（obsidian-mcp 不使用）。Vault 読み書きは本人へ明示報告（定常メンテ＝Fragments 昇格・棚卸し対処は個別報告不要）。
## AI主導の想起
- 想起は Knowledge の教訓と Decisions の本人の判断を同じ部品で扱い、付けてある「単語」が発言に含まれるものを、一覧（1行の説明・当たった単語・置き場所）で渡す。同じ会話で同じものは1回だけ（要約の後はもう一度出る＝[[Decisions/2026-12-26-recall-once-per-conversation]]）。気になる道具の一覧（[[Projects/adoption-candidates]]）も、同じ部品が別の枠で渡す（扱い＝[[Preferences/mac-leader]] §2・[[Decisions/2026-12-26-tool-list-connected]]）。**読むかはリーダーが話の中身で決める**＝やることがはっきりした指示だけなら読まない。相談・議論・指摘・決まりや仕組みを変える話なら、関係しそうなものを読んでから答える（[[Decisions/2026-12-26-recall-by-words]]）。規則化済み・規則の理由も対象。退役・撤回・白紙化と「1行／単語／効く場面」の欠け、「単語: なし」は対象外。別の判定口を作らない（[[Decisions/2026-11-02-use-decisions-recall-and-rule-change]]）。
- 工程の節目（要件定義・設計・企画書・レビューの着手前）にリーダーが場面語で同じ想起を1回回し、出典の本文を読んでから始める。手動の口＝[[Knowledge/external-brain-guide#想起の役目と手動の口]]。合うものが無ければ何も出さず、必要な検索は別途行う（[[Decisions/2026-09-23-situational-aliases-and-milestone-recall]]）。
## 起動時ヘルス警告・綻びの扱い
- 起動時のヘルス警告と、案件の `status` の扱い＝[[Preferences/mac-leader]] §8。
- **綻びは読み時に直す**: 鮮度（`review_by` 超過・古い外部可変情報＝一次情報で再確認→`updated` 引き直し。内部の決定ノートは対象外）／リンク切れ（張り直す or 除去）。⚠️ サブ機で Preferences 内のリンク先が無いのは常態＝リンク切れに数えない（[[Preferences/core-workflow]] §4）。
- **撤回・白紙化バナー**: 失効ノート（Decisions 含む）は冒頭に「⚠️白紙化済み/撤回済み（日付＋出典）」バナー（本文は書き換えない）。**バナー付きノートを新文脈の材料に使わない**（再採用は本人の明示指示のみ）。
