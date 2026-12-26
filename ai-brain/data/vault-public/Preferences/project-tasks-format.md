---
date: 2026-09-22
updated: 2026-12-26
tags: [preference, project, tasks]
project: takumi009-ai-env
related:
  - "[[Decisions/2026-12-26-project-note-overview-only]]"
  - "[[Decisions/2026-11-01-agents-md-no-rules]]"
  - "[[Preferences/vault-operation]]"
  - "[[Decisions/2026-09-18-task-pane-format-v4]]"
  - "[[Decisions/2026-09-21-project-wait-by-version-v6]]"
  - "[[Decisions/2026-09-22-project-frame-focus-arrow-v7]]"
  - "[[Preferences/project-note-sample]]"
  - "[[Decisions/2026-09-23-project-note-standard]]"
  - "[[Decisions/2026-10-04-project-note-tasks-docs-split]]"
aliases:
  - "Tasks 節の書き方"
  - "wait_until の書き方"
  - "Project 枠"
  - "Projects の frontmatter"
  - "Projects ノートの型"
  - "Projects の起票"
---
# 案件ノートと作業の一覧の書き方
[[Preferences/vault-operation]] の下位規則。外部脳の案件ノート（`Projects/<案件>.md`）と、案件のフォルダの作業の一覧（`docs/tasks.md`）の書式の正本。

## どこに何を書くか（[[Decisions/2026-12-26-project-note-overview-only]]）
- **案件ノートは概要だけ**＝案件を始めるときにリーダーが最初に読む申し送り。全体 2,000 字を目安に保つ。
- **進め方の約束**（案件ノート）＝この案件で**どう動くか**。AI や人の動き方を縛る。破ると本人との約束を破ることになる。
- **製品の決まり**（案件のフォルダの `docs/requirements.md`）＝作るものが**どうあるべきか**。出来上がりを縛る。破ると違うものが出来上がる。
- 見分け方＝「AI は〜する」と言えるなら進め方の約束、「この製品は〜である」と言えるなら製品の決まり。両方をまとめて「守ること」と呼ばない。
- **作業の一覧**＝`docs/tasks.md`。**経緯**（いつ・なぜ決めたか、撤回した案）＝`docs/requirements-notes.md`。本人の判断の理由＝Decisions。日々の出来事＝Fragments。
- **同じことが新しく決まったら、足さずに書き換える**。古い方は経緯へ移す。
- 案件のフォルダが無い案件は、`~/Workspace/Projects/<案件>/docs/` を作って同じ形にする。

## 案件ノートの型
- **frontmatter の固定キー**＝date／updated／tags／project／status／next／aliases／related（待ちがある案件だけ wait_until＝`YYYY-MM-DDTHH:MM`。待つ間も `status` は `active` のままにし、過ぎた値は次に触るときに消す）。`project` はノート名と同じ値。`status` は `active`／`paused`／`completed`／`closed` の4値で、本人が決めた状態をリーダーが反映する。`next` は15文字以内。
- **本文は4節・この順・見出し固定**＝①`## 目的`（2〜3行）②`## 進め方の約束`（1行1件・5件くらいまで・理由は Decision へリンク）③`## 今どこ・次に何を`（今の状態1〜2行・次にやること1〜3個。書き換えて更新し、追記しない）④`## 正本の所在`（案件のフォルダと、よく使う資料だけ。個々の途中資料は並べない）。空の節も見出しは残す。
- **書かないもの**＝製品の決まり・作業の一覧・経緯・日付見出しの積み上げ。
- **起票**＝新規案件はリーダーが [[Preferences/project-note-sample]] を複製して埋める（[[Preferences/core-workflow]] §1「Projects ノートは着手の前」）。既存の長いノートは、次に触るときにこの型へ直す。**元の本文を `docs/requirements-notes.md` へ丸ごと写してから**書き直す。
- 週次の棚卸しが、2,000 字を超えた進行中の案件ノートを知らせる。

## 案件を進めるとき
- 案件ノート → `docs/tasks.md` → `docs/requirements.md` の、これから触る部分、の順に読んでから始める。
- **書く時機**＝工程の節目に加え、本人の意図・決定がまだ書かれていない状態で大きな読み込み・長い処理へ進む前と、要約が近いとき（中身の対応表＝[[Preferences/session-handoff]]「先に書く」）。

## 作業の一覧（docs/tasks.md）の型
- `### <作業のまとまりの名前>` → `- [ ]`（まだ）／`- [/]`（進行中）／`- [x]`（済み）。1行は**工程単位**（1ワーカーの起動〜完了、または1つの確認）。工程が終わるごとにリーダーが印と案件ノートの `next` をすぐ書く（[[Decisions/2026-10-04-leader-vault-light-writes-no-gate]]）。
- 本人が読んで分かる言葉で短く書く＝名前は目的だけで20文字以内、1行は「動詞句」で25文字以内。記号・番号・内部名を持ち込まない（[[Decisions/2026-10-11-plain-words-for-the-user]]）。
- まとまりが全部 `[x]` になったら、見出しごと消す。結果は経緯（`docs/requirements-notes.md`）か Decision に残す。

## 三段の体制のとき
- **起票**＝初期ノートは目的・ゴールを本人と決めた後、マックリーダーが作る。③は「親の作業一覧の作成待ち」とし、仮の工程・枠・体制を埋めない。存在確認は親の起動前に済ませる。親は初回にノートを読み、作業一覧と見積り・停止点・体制を作り、マックリーダーの取り次ぎで本人承認を得てから `docs/tasks.md` と「次に何を」へ反映する。以後の更新・記号・next は親（[[Decisions/2026-11-03-three-tier-team-stage1]]）。
- **全案件の一覧への接続**＝案件の所在・担当表と状態記録の保存先を④正本の所在から辿れるようにする。立ち上げ時はマックリーダーが予定先と親未起動を書き、親の登録後は実際の保存先との対応を確かめる。以後の変更と締めの参照確認は親が行い、一覧に効く対応の変更はマックリーダーへ報告する。
- 一覧は案件ノートから作る。参照が欠ける案件を親未起動・0人と推測せず、未接続・未確認とする。一覧の取得や経過時間だけで status・作業の印・待ち日時を更新せず、子の逐次状態を案件ノートへ複写しない（[[Decisions/2026-11-03-three-tier-team-stage4]]）。
