---
date: 2026-06-22
updated: 2026-12-26
tags: [preference, blog, note, canvas, workflow]
project: blog-platform
related:
  - "[[Decisions/2026-12-26-small-rules-merge]]"
  - "[[Projects/channel-strategy]]"
  - "[[Preferences/profile]]"
  - "[[Decisions/2026-11-01-rule-relaxation]]"
  - "[[Projects/blog-platform]]"
  - "[[Knowledge/obsidian-canvas-to-note]]"
  - "[[Preferences/coding-delegation]]"
aliases:
  - "ブログ書いたら提案"
  - "作業完了後の一声"
  - "完了報告"
  - "マインドマップCanvas"
  - "章構成Canvas"
---
# note記事を Canvas 経由で作るワークフロー

note 記事を書くとき、いきなり本文を書かず **JSON Canvas で構成を組んでから下書き化**する。

## 3ステップ（この順で進める）
1. **マインドマップ Canvas を作る**（発想を広げる）。中心テーマ → 枝(章候補) → サブノード(要点)、edge で接続。素材は外部脳の知見ノートを `file` ノードで参照。
2. **章構成 Canvas に直す**（記事の流れにする）。枝＝章候補を「読む順」に並べ替え・束ね、各章に**狙い(1行)**を添える。導入と結論で挟む。note は章を欲張らない（5〜6ブロック目安）。
3. **Markdown 下書きにする**。確定した章構成 Canvas を設計図に note 下書き `.md` を生成 → 以降は既存の執筆ワークフロー（[[Projects/blog-platform]]：drafts → `save_draft` → 公開 → published/移動）へ。

## 進め方の決め事
- **マインドマップと章構成は別ファイルで残す**（`<slug>-mindmap.canvas` と `<slug>-outline.canvas`）。発想用と設計図用を両方残すと次回の編集がしやすい。
- **リーダーとワーカーの合議で作ってよい**：リーダーが論点を設定し、ワーカーが対案・レビューに参加する。**Vault への書込はリーダー自身**。ワーカーは記録候補を最終報告で申告する（[[Preferences/vault-operation]]）。レビュアー専任と `Blogs/` の書込許可の経緯＝[[Decisions/2026-07-05-codex-reviewer-only]]・[[Decisions/2026-06-28-codex-blogs-explorations-write]]。
- **「下書きは見ない」で作る指定があり得る**：既存下書きに引っ張られずテーマから起こしたい時は、ワーカーにも下書きパスを読ませない指示を明示する。
- 使う skill は **`kepano/obsidian-skills` の `json-canvas`**（導入済み。詳細 [[Knowledge/obsidian-canvas-to-note]]）。

## 実装上の注意（ハマりどころ）
- `.canvas` は JSON エンコーダで生成し、引用符・改行を JSON として正しく符号化する。
- 作成後は必ず検証：JSON妥当・node/edgeのID重複なし・dangling edgeなし・`file` 参照先が実在するか（`jq` でチェック）。
- ノードIDは一意であればよい。`file` パスは Vault ルートからの相対。

**Why:** いきなり本文だと構成がぶれる。Canvas で「広げる→流れに直す→書く」と段階を踏むと、切り口が固まり手戻りが減る。設計図(Canvas)が残るので次回の改稿も速い。
**How to apply:** note記事の依頼が来たら、まずマインドマップCanvas→章構成Canvas→md下書き の順で進める。各Canvasは別ファイルで残し、合議を使ってよいが Vault への書込はリーダー自身。

## 作業が終わったら「ブログ書いたら？」と提案する
継続してブログを書く方針（コンテストの有無は問わない）。

### ルール
**何かしらまとまった作業が終わるたびに、リーダーから「これ、ブログにしたらどうですか？」と一言提案する。** ブログは note 運用（[[Projects/blog-platform]]）、路線は「やってみた／制作ログ・日記」「失敗もそのまま」。作業の副産物をそのままネタにできる。

### How to apply
- **対象**: 区切りのつく実作業（機能実装・調査・自動化・配信まわり・トラブル解決・何か作って動いた等）が一段落したとき。
- **やらない**: 些末な一問一答・確認だけ・連続作業の途中。毎ターン機械的に言うとうるさいので、リーダーが「ネタになる作業だった」と判断したときだけ。
- **言い方**: 短く一言。押し付けない。例「これ、そのままブログのネタになりそう。書いときます？」。本人が乗ったら下書きワークフロー（[[Projects/blog-platform]] のフロー：リーダーが下書き→Blogs/drafts/）へ。
- **乗らなくても種は残す**: 声かけにその場で乗らなくても、ネタになりそうな断片は [[Preferences/fragments-workflow|Fragments]] に即時 capture しておく（記事化は後から Fragments を素材にできる）。
- **Why**: 作業の副産物をそのまま残す低コスト継続を望んでいるため。ネタ出しの起点をリーダーが担うと書き始めのハードルが下がる。

> これは hook ではなく「リーダーの判断で声かけする」working-style。機械的全ターン発火は不要（むしろNG）。
