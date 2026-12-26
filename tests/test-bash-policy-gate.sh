#!/usr/bin/env bash
# core/connect/claude-code/bash-policy-gate.sh のユニットテスト（ラフ＝規則ごとに陽性 1・陰性 1
# ＋不正入力 1。値の一致は deny 理由の先頭語だけ）。
#
# 実 ~/.claude・実Vaultには一切依存しない。PreToolUse フックの実際の呼び出し
# 形式＝`{"tool_input":{"command":"..."}}` を jq で組み立てて標準入力から渡し、
# 標準出力の deny JSON の有無・理由文の先頭語で判定する（フックは deny の場合も
# 含め常に `exit 0` を返す契約＝bash-danger-gate と同じ。exit code では判定
# できない）。様式は tests/test-bash-danger-gate.sh に合わせる。
#
# 公開ガードの拒否と通過を確認する。
#
# 実行方法: bash tests/test-bash-policy-gate.sh

set -uo pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$TESTS_DIR/.." && pwd)"
HOOK="$REPO_ROOT/core/connect/claude-code/bash-policy-gate.sh"

PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); echo "  ok - $1"; }
fail_case() { FAIL=$((FAIL + 1)); echo "  NG - $1"; }

# フックへ JSON 入力を渡す。
run_hook() {
  local cmd="$1"
  jq -n --arg cmd "$cmd" '{tool_input:{command:$cmd}}' \
    | bash "$HOOK"
}

assert_allowed() {
  local desc="$1" cmd="$2" out
  out="$(run_hook "$cmd")"
  if [ -z "$out" ]; then
    pass "$desc"
  else
    fail_case "$desc (denyされてしまった。cmd=[$cmd] out=[$out])"
  fi
}

# reason_substr＝deny 理由の先頭語（別規則の誤発火を見分けるためだけ）。
assert_denied() {
  local desc="$1" cmd="$2" reason_substr="${3:-}" out
  out="$(run_hook "$cmd")"
  if ! printf '%s' "$out" | grep -q '"permissionDecision":"deny"'; then
    fail_case "$desc (denyされなかった。cmd=[$cmd] out=[$out])"
    return
  fi
  if ! printf '%s' "$out" | jq -e . >/dev/null 2>&1; then
    fail_case "$desc (deny 出力が JSON として不正。out=[$out])"
    return
  fi
  if [ -n "$reason_substr" ] && ! printf '%s' "$out" | grep -qF "$reason_substr"; then
    fail_case "$desc (denyされたが想定と別ルールが発火した可能性。cmd=[$cmd] out=[$out])"
    return
  fi
  pass "$desc"
}

echo "=== 1. R1 公開ガード: gh repo create --public は deny・--private は allow ==="
assert_denied "gh repo create foo --public は deny・正本参照" "gh repo create foo --public" "~/Data/obsidian/Preferences/absolute-rules.md"
assert_allowed "gh repo create foo --private は allow" "gh repo create foo --private"

echo "=== 2. R2 ワーカー起動: run_in_background 以外は deny・背景と読むだけ・文中は allow ==="
run_hook_bg() {
  jq -n --arg cmd "$1" '{tool_input:{command:$cmd,run_in_background:true}}' | bash "$HOOK"
}
assert_denied "& で背景にした codex-exec.sh は deny" "team/connect/codex/codex-exec.sh --role implementer --out o > log 2>&1 &" "WRAPPER_NOT_BACKGROUND"
assert_denied "nohup の claude-exec.sh は deny" "nohup team/connect/claude-code/claude-exec.sh --role verifier --out o &" "WRAPPER_NOT_BACKGROUND"
assert_denied "cd のあとの前面起動は deny" "cd /x && ~/w/codex-exec.sh --role test-writer --out o" "WRAPPER_NOT_BACKGROUND"
out="$(run_hook_bg "team/connect/codex/codex-exec.sh --role implementer --out o > log 2>&1")"
if [ -z "$out" ]; then pass "run_in_background の codex-exec.sh は allow"; else fail_case "run_in_background が deny された out=[$out]"; fi
assert_allowed "ラッパーを読むだけ（sed）は allow" "sed -n 1,40p team/connect/codex/codex-exec.sh"
assert_allowed "引用符の中の文字列は allow" "echo \"x codex-exec.sh --role y\" > note.md"

echo "=== 4. 不正入力: 空 stdin・tool_input 欠落 → 無出力 exit 0（fail-silent） ==="
out="$(printf '' | bash "$HOOK")"; rc=$?
if [ -z "$out" ] && [ "$rc" -eq 0 ]; then
  pass "空 stdin は無出力 exit 0"
else
  fail_case "空 stdin で出力または非 0 (rc=$rc out=[$out])"
fi
echo
echo "=== summary: $PASS passed, $FAIL failed ==="
[[ "$FAIL" -eq 0 ]]
