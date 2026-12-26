#!/bin/bash
# UserPromptSubmit hook: この会話の作業全体の一覧の残りを、発言のたびに AI へ渡す（途中を区切りと取り違えて push などを頼ませない）。
# 一覧＝会話の番号ごとの markdown。`- [ ]`／`- [x]` が作業、「## 全部終わってから」より下が最後にすること。書くのは AI。
# 全部終わった一覧は、次の発言のときに done/ へ移す＝画面から消え、次の作業は新しい一覧で始まる。古い一覧は消す。
# 環境変数: AIENV_WORKLIST_DIR（一覧の置き場。既定 ~/.claude/logs/worklist）・AIENV_WORKLIST_KEEP_DAYS（残す日数。既定 30）。どの失敗経路でも exit 0。
# 経緯＝[[Decisions/2026-12-26-worklist-shown-every-turn]]
INPUT="$(cat 2>/dev/null)"
SESSION="$(printf '%s' "$INPUT" | jq -r 'select((.agent_type // "") == "") | .session_id // ""' 2>/dev/null)"
case "$SESSION" in ''|*[!A-Za-z0-9_-]*) exit 0 ;; esac
DIR="${AIENV_WORKLIST_DIR:-$HOME/.claude/logs/worklist}"
FILE="$DIR/$SESSION.md"
KEEP_DAYS="${AIENV_WORKLIST_KEEP_DAYS:-30}"

if [ -f "$FILE" ] && awk '
  /^## 全部終わってから/ { last = 1; next }
  /^- \[x\] / { done++; next }
  /^- \[ \] / || (last && /^- /) { left++ }
  END { exit !(done && !left) }' "$FILE" 2>/dev/null; then
  OLD="$DIR/done/$SESSION-$(date +%s).md"
  mkdir -p "$DIR/done" && mv "$FILE" "$OLD" 2>/dev/null &&
    printf '【作業一覧】前の一覧は全部終わったので片付けた（%s）。本人がまだ続きだと言ったら %s へ戻して足す\n' "$OLD" "$FILE"
fi

if [ ! -f "$FILE" ]; then  # 会話の番号の形をした名前のファイルだけを消す
  case "$KEEP_DAYS" in ''|*[!0-9]*) ;; *)
    find "$DIR" -maxdepth 2 -type f -name '????????-????-????-????-????????????*.md' -mtime "+$KEEP_DAYS" -delete 2>/dev/null ;;
  esac
fi

if ! grep -q '^- \[[ x]\] ' "$FILE" 2>/dev/null; then
  printf '【作業一覧】まだ無い。頼まれた作業が2つ以上なら、始める前に全体の一覧を %s に書き（「- [ ] 作業」、1つ20文字くらいまで、下に「## 全部終わってから」）、本人に見せて「全部終わったら区切り、で合ってますか」と確かめる\n' "$FILE"
  exit 0
fi

awk -v file="$FILE" '
  /^## 全部終わってから/ { last = 1; next }
  last && /^- / {  # 印の無い行も、まだしていないこととして読む
    if ($0 !~ /^- \[x\]/) { name = $0; sub(/^- (\[ \] )?/, "", name); after = after (after ? "、" : "") name }
    next
  }
  /^- \[[ x]\] / {
    name = substr($0, 7)
    total++
    if ($0 ~ /^- \[x\]/) done++; else left = left (left ? "、" : "") name
  }
  END {
    if (total > done) {
      printf "【作業一覧】%d のうち %d 終わり。まだ区切りではない。残り: %s", total, done, left
      if (after) printf "。全部終わってから: %s（それまで本人に頼まない・話題に出さない）", after
      printf "。残りが終わったら、本人に「ここまでで区切り、で合ってますか」と確かめる"
    } else {
      printf "【作業一覧】%d 全部終わり。本人に「ここまでで区切り、で合ってますか」と確かめる", total
      if (after) printf "。そのあとで: %s", after
    }
    printf "。増えた作業は足して本人に見せる。一覧: %s\n", file
  }' "$FILE" 2>/dev/null
exit 0
