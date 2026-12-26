#!/usr/bin/env bash
# 実環境に効く場所での AI の直接コミットを止める pre-commit の受入テスト（一時リポジトリだけを使う）。
# 実行: bash tests/test-live-commit-guard.sh
set -uo pipefail
HOOK="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/core/connect/git/live-commit-guard.sh"
PASS=0; FAIL=0
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
export HOME="$WORK" GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
unset CLAUDECODE CODEX_THREAD_ID
R="$WORK/live"; git init -q -b main "$R"; ln -s "$HOOK" "$R/.git/hooks/pre-commit"
try() { # <名前> <期待 ok|ng> <場所> <ファイル> [環境変数...]
  local name="$1" want="$2" dir="$3" file="$4" got=ok; shift 4
  mkdir -p "$dir/$(dirname "$file")"; echo "$RANDOM$name" >> "$dir/$file"; git -C "$dir" add "$file"
  env "$@" git -C "$dir" commit -q -m x -- "$file" 2>"$WORK/err" || got=ng
  if [ "$got" = "$want" ]; then PASS=$((PASS+1)); echo "  ok - $name"
  else FAIL=$((FAIL+1)); echo "  NG - $name（$got）: $(cat "$WORK/err")"; fi
}
try "人のコミットは止めない" ok "$R" a.txt X=1
try "Claude の直接コミットは止める" ng "$R" a.txt CLAUDECODE=1
grep -q 'worktree add' "$WORK/err" && PASS=$((PASS+1)) || { FAIL=$((FAIL+1)); echo "  NG - 直し方の案内が無い"; }
try "Codex の直接コミットも止める" ng "$R" a.txt CODEX_THREAD_ID=t
git -C "$R" reset -q --hard
if CLAUDECODE=1 git -C "$R" commit -q --allow-empty -m x 2>/dev/null; then FAIL=$((FAIL+1)); echo "  NG - 空のコミットが通った"; else PASS=$((PASS+1)); echo "  ok - 空のコミットも止める"; fi
try "公開用の写しだけなら通す" ok "$R" ai-brain/data/vault-public/n.md CLAUDECODE=1
git -C "$R" reset -q --hard; git -C "$R" worktree add -q -b fix "$WORK/side" main
try "別の作業場所でのコミットは通す" ok "$WORK/side" b.txt CLAUDECODE=1
if CLAUDECODE=1 git -C "$R" merge -q --ff-only fix; then PASS=$((PASS+1)); echo "  ok - 取り込みは通す"; else FAIL=$((FAIL+1)); echo "  NG - 取り込みが止まった"; fi
echo "=== summary: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
