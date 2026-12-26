---
date: 2026-09-23
updated: 2026-10-04
tags: [preference, project, sample, template]
project: external-brain
related:
  - "[[Preferences/project-tasks-format]]"
  - "[[Preferences/vault-operation]]"
  - "[[Preferences/core-workflow]]"
  - "[[Decisions/2026-09-23-project-note-standard]]"
aliases:
  - "Projects起票テンプレ"
  - "プロジェクトノートのサンプル"
  - "案件ノートの型"
  - "起票サンプル"
---
# 案件ノートのサンプル（起票時にこれを複製して埋める）
> 規則の正本＝[[Preferences/project-tasks-format]]。複製したら `<…>` を埋め、この引用ブロックは消す。空の節も見出しは残す。

```markdown
---
date: <YYYY-MM-DD>
updated: <YYYY-MM-DD>
tags: [project, <領域タグ>]
project: <案件の slug（ノート名と同じ）>
status: active
next: "<15字以内・次の一手>"
related:
  - "[[Decisions/<関連する判断>]]"
aliases:
  - "<実際に打ちそうな語 1〜5 個・汎用語は不可>"
---
# <案件名>

## 目的
<なぜやるか・完成したら何が起きてほしいか。本人の言葉で 2〜3 行>

## 進め方の約束
- <この案件でどう動くか。1 行 1 件・5 件くらいまで。理由は Decision へリンク>

## 今どこ・次に何を
- 今: <1〜2 行。書き換えて更新する（追記しない）>
- 次: <1〜3 個>

## 正本の所在
- 案件のフォルダ: ~/Workspace/Projects/<slug>/
- 作業の一覧: docs/tasks.md ／ 製品の決まり: docs/requirements.md ／ 経緯: docs/requirements-notes.md ／ 設計: docs/design.md
```
