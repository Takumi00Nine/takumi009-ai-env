#!/bin/bash
# UserPromptSubmit hook: 本人の発言に今と違うモードの名前があれば、切り替えコマンドを 1 行で思い出させる。
# 切り替えはしない（話題に出ただけのことがあるため、決めるのは AI）。どの失敗経路でも無出力・exit 0。
# 経緯＝[[Decisions/2026-12-26-mode-notes-and-boot-injection]]
INPUT="$(cat 2>/dev/null)"
case "$INPUT" in *単独*|*軽量*|*チーム*) ;; *) exit 0 ;; esac  # ほとんどの発言はここで終わる
PROMPT="$(printf '%s' "$INPUT" | jq -r 'select((.agent_type // "") == "") | .prompt // ""' 2>/dev/null)"
SESSION="$(printf '%s' "$INPUT" | jq -r '.session_id // ""' 2>/dev/null)"
[ -n "$PROMPT" ] || exit 0

src="${BASH_SOURCE[0]}"
while [ -L "$src" ]; do
  dir="$(cd -P "$(dirname "$src")" && pwd)"; src="$(readlink "$src")"
  case "$src" in /*) ;; *) src="$dir/$src" ;; esac
done
TOOL="$(cd -P "$(dirname "$src")/../../executor" 2>/dev/null && pwd)/session_mode.py"
CURRENT="$(python3 "$TOOL" current --session "$SESSION" 2>/dev/null)" || exit 0

for pair in 単独:solo 軽量:lean チーム:team; do
  name="${pair%%:*}"; mode="${pair#*:}"
  [ "$mode" = "$CURRENT" ] && continue
  case "$PROMPT" in
    *"$name"モード*|*"$name"に切り替え*|*"$name"に変え*|*"$name"で進め*|*"$name"でやって*)
      printf '【モード】今＝%s。本人がモードを変えると言っているなら、次の作業の前に `python3 %s switch <solo|lean|team>` を実行し、出てきた決まりに従う（話題に出ただけなら何もしない）\n' "$CURRENT" "$TOOL"
      exit 0 ;;
  esac
done
exit 0
