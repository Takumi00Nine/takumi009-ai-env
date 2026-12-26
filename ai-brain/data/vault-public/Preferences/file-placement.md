---
date: 2026-06-14
updated: 2026-12-26
tags: [preference, files, placement]
project: meta
related:
  - "[[Knowledge/codex-mcp]]"
  - "[[Projects/takumi009-ai-env]]"
aliases:
  - "成果物の置き場所"
  - "~/Workspace配下"
  - "作業フォルダの決まり"
  - "作業場所の決まり"
---

# 作業フォルダと成果物の置き場所ルール

- 作業はすべて `~/Workspace` の下で行う（終わった案件の置き場 `~/Archive` は作業場所ではない）。直下は `Projects` と `Tools` だけにする。リーダー・ワーカーとも `~/Workspace` で起動する。Claude のとき：起動は `cct`。
- 案件は「目的があり、終わる取り組み」。`Projects/<案件ノート名>/` に1つのフォルダを作る。中は `docs`・`work`・`output`。`docs` に置くのは4本だけ（`requirements.md`・`requirements-notes.md`・`design.md`・`design-notes.md`＝版番号を付けず書き直す）。`work` は使い捨てで、要点を案件ノートへ書いてから締めで消す（ゴミ箱へ）＝[[Decisions/2026-11-01-doc-management]]。
- 成果物は、生まれた案件の `output` に置く。完成しても、案件のフォルダから取り出さない。
- **終わった案件のフォルダは、作業場所の外の `~/Archive/Projects/<案件ノート名>/` へ移す**（[[Decisions/2026-12-26-archive-finished-projects]]）。
  - いつ・何を＝本人が案件を終わり（`closed`）か完成（`completed`）と決めたとき、リーダーがその場でフォルダごと移す。進行中（`active`）とお休み（`paused`）は移さない。
  - 移す前に確かめること＝その場所を使っているプログラム・設定が無いか。あれば移さず、本人に伝える。
  - 案件ノート（Vault の Projects）は動かさない。案件ノートと Knowledge に書いてある場所は、新しい場所へ書き直す。日々の記録や過去の判断に書かれた古い場所は直さない。
  - 読むのは、本人に頼まれたときだけ。本人が再開すると言ったら、元の `~/Workspace/Projects/` へ戻し、案件ノートの場所も戻す。
- プログラムは `output/<名前>/` に一式で置く。git 保管庫なら、そこが保管庫のいちばん上になる。
- **担当表と状態記録は締め後も残す（三段の体制）**＝プロジェクトリーダーの担当表と、機械可読の状態変化の履歴・最終形は、完成成果に付随する案件の記録として `output` に残す。プログラムの git 保管庫の外に置き、公開する成果と分ける。締めで消す `work` には置かず、案件ノートから参照する。体制節の要点は締めで案件ノートへ移し、受入テストの退役後も体制の経緯を追えるようにする。個々の依頼・返事・生ログを恒久保存する意味ではない（[[Decisions/2026-11-03-three-tier-team-stage1]]）。
- 道具は、最初は生まれた案件の中に置く。2つ目の案件で使い始めたら `Tools/<名前>/` へ移す。環境全体を支える道具（takumi009-ai-env・dotfiles など）は、最初から `Tools` に置く。詳細＝[[Preferences/tools-folder]]。
- 作業途中のもの（作業役への依頼文と返事、試作、調べた結果）は `/tmp`（scratchpad を含む）に置かず、案件の `work` に置く。
- 新しい案件は、最初からこの形で作る。
- **例外：ブログ（note）記事 → Obsidian Vault の `Blogs/`**。同期・検索・リンクで管理したいため Vault 内に置く。**書きかけ＝`Blogs/drafts/`／公開済み＝`Blogs/published/`**（公開後にリーダーが記事md＋見出し画像をdrafts→publishedへ移動）。Vault の既存4フォルダ（Knowledge/Decisions/Preferences/Projects＝リーダーが編集する知識）とは別物の**共作コンテンツ**で、ユーザーも編集する。**外部脳（AI記憶）の対象外**（Vault 同居は Obsidian で扱うため＝[[Decisions/2026-07-15-blogs-explorations-out-of-external-brain]]）。**資料化はユーザー（人間）向けの形式で作る**（眺めやすさ優先。方向性 [[Preferences/vault-operation]]）。Blog には**完成記事のみ**置き、AI向けの未確定な「ブログの種」は [[Preferences/fragments-workflow|Fragments]] に分離する。秘密情報は置かない（note認証 state file は Vault 外 `~/.claude/note-post-mcp/` のまま）。詳細フロー [[Projects/blog-platform]]。

**Why:** 置き場を1か所の決まった形にそろえ、Claude と Codex のどちらが作業しても、どこに何があるか（現行の文書・途中のもの・成果物）を迷わないようにするため（2026-10-30 本人裁定・共通環境の一本化）。

**How to apply:** 新しい案件を始めるときは、まず `~/Workspace/Projects/<案件ノート名>/` に docs・work・output を作る。旧 ~/work・~/Claude・~/Codex は存在しない。
