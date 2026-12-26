#!/usr/bin/env bash
# 作業一覧を発言のたびに渡すフックの受入テスト（一覧の置き場は一時フォルダ）。
# 実行: bash tests/test-worklist-remind.sh
set -uo pipefail
HOOK="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/team/connect/claude-code/worklist-remind.sh"
PASS=0; FAIL=0
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
export AIENV_WORKLIST_DIR="$WORK"
IN='{"session_id":"s1","prompt":"x"}'
run() { printf '%s' "${1:-$IN}" | bash "$HOOK"; }
want() { # <名前> <本文> <含む語> [<含まない語>]
  if [[ "$2" == *"$3"* ]] && { [ -z "${4:-}" ] || [[ "$2" != *"$4"* ]]; }; then PASS=$((PASS+1)); echo "  ok - $1"
  else FAIL=$((FAIL+1)); echo "  NG - $1: $2"; fi
}
want "一覧が無ければ、先に作って確かめるよう伝える" "$(run)" "まだ無い" "区切りではない"
printf '# 作業一覧\n- [x] 整理\n- [ ] 試し\n- [ ] 記録\n\n## 全部終わってから\n- [ ] push\n' > "$WORK/s1.md"
out="$(run)"
want "残りがあれば、まだ区切りではないと伝える" "$out" "3 のうち 1 終わり。まだ区切りではない。残り: 試し、記録" "全部終わり。"
want "最後にすることは、作業の数に入れず分けて伝える" "$out" "全部終わってから: push（それまで本人に頼まない"
sed -i.bak -e 's/\[ \] 試し/[x] 試し/' -e 's/\[ \] 記録/[x] 記録/' "$WORK/s1.md"
want "全部終わったら、区切りかを本人に確かめるよう伝える" "$(run)" "そのあとで: push" "まだ区切りではない"
printf -- '- [ ] 整理\n## 全部終わってから\n- push\n- [x] 報告\n' > "$WORK/s3.md"
want "最後にすることは、印が無くても読み、済んだものは出さない" "$(run '{"session_id":"s3"}')" "全部終わってから: push（" "報告"
want "別の会話の一覧は出さない" "$(run '{"session_id":"s2"}')" "まだ無い" "push"
printf -- '- [x] 整理\n## 全部終わってから\n- [x] push\n' > "$WORK/s4.md"
want "全部済んだ一覧は、次の発言で片付ける" "$(run '{"session_id":"s4"}')" "前の一覧は全部終わったので片付けた"
want "片付けたあとは、新しい一覧から始める" "$([ -e "$WORK/s4.md" ] && echo 残った; ls "$WORK/done")$(run '{"session_id":"s4"}')" "まだ無い" "残った"
U=11111111-2222-3333-4444-555555555555
for f in "$U.md" "done/$U-1.md" "memo.md"; do echo x > "$WORK/$f"; touch -t 202001010000 "$WORK/$f"; done
echo x > "$WORK/${U/1/9}.md"
run '{"session_id":"s5"}' > /dev/null
want "古い一覧だけを消し、新しい一覧とほかのファイルは残す" "$(ls "$WORK" "$WORK/done")" "${U/1/9}.md" "$U"
want "名前の形が違うファイルは消さない" "$(ls "$WORK")" "memo.md"
if [ -z "$(run '{"session_id":"s1","agent_type":"verifier"}')$(run '{"session_id":"../s1"}')$(run 'こわれた入力')" ]; then PASS=$((PASS+1)); echo "  ok - ワーカー・不正な番号・壊れた入力では何も出さない"
else FAIL=$((FAIL+1)); echo "  NG - 何も出さないはずの入力で出た"; fi
echo "=== summary: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
