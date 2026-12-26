#!/bin/bash
# git の pre-commit: 実環境へ効くフォルダ（ai-env・dotfiles の元の作業ツリー）で、AI が直接コミットするのを止める。
# 通すもの＝人のコミット／別の作業場所（worktree）でのコミット／公開用の写しだけのコミット。取り込み（ff merge）では呼ばれない。
# install-main.sh が両リポジトリの .git/hooks/pre-commit へリンクする。経緯＝[[Decisions/2026-12-26-live-commit-guard]]
[ -n "${CLAUDECODE:-}${CODEX_THREAD_ID:-}" ] || exit 0
[ "$(cd "$(git rev-parse --git-dir)" && pwd -P)" = "$(cd "$(git rev-parse --git-common-dir)" && pwd -P)" ] || exit 0
staged="$(git diff --cached --name-only)"
if [ -n "$staged" ] && ! grep -qv '^ai-brain/data/vault-public/' <<<"$staged"; then exit 0; fi

top="$(git rev-parse --show-toplevel)"
cat >&2 <<MSG
ここは実環境に効く場所なので、直接コミットできません: $top
別の作業場所で直してから取り込んでください（1行の直しでも同じ）:
  git -C "$top" worktree add -b <ブランチ名> "$top-<名前>" main
  （そこで直してコミットし、テストする）
  git -C "$top" merge --ff-only <ブランチ名>
MSG
exit 1
