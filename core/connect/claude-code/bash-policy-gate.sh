#!/bin/bash
# PreToolUse(Bash): 公開ガード（R1）とワーカー起動の形（R2）。deny JSON を返し、終了コードは常に0。

input=$(cat)
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // ""' 2>/dev/null)
bg=$(printf '%s' "$input" | jq -r '.tool_input.run_in_background // false' 2>/dev/null)

deny() {
  jq -cn --arg reason "$1" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$reason}}'
  exit 0
}

# R1 公開ガード（5 分岐）
if printf '%s' "$cmd" | grep -Eqi '(^|[[:space:]/])gh[[:space:]]+repo[[:space:]]+create' && printf '%s' "$cmd" | grep -Eq -- '--public([[:space:]]|=|$)'; then
  deny 'PUBLIC_CREATE_DENIED: gh repo create --public。正本: ~/Data/obsidian/Preferences/absolute-rules.md ②・~/Data/obsidian/Preferences/git-workflow.md'
fi
if printf '%s' "$cmd" | grep -Eqi '(^|[[:space:]/])gh[[:space:]]+repo[[:space:]]+edit' && printf '%s' "$cmd" | grep -Eqi -- '--visibility[[:space:]=]+public'; then
  deny 'PUBLIC_VISIBILITY_DENIED: gh repo edit --visibility public。正本: ~/Data/obsidian/Preferences/absolute-rules.md ②・~/Data/obsidian/Preferences/git-workflow.md'
fi
if printf '%s' "$cmd" | grep -Eqi '(^|[[:space:]/])gh[[:space:]]+repo[[:space:]]+create' && ! printf '%s' "$cmd" | grep -Eq -- '--private([[:space:]]|=|$)'; then
  deny 'PRIVATE_ARGUMENT_MISSING: gh repo create の --private なし。正本: ~/Data/obsidian/Preferences/absolute-rules.md ②・~/Data/obsidian/Preferences/git-workflow.md'
fi
if printf '%s' "$cmd" | grep -Eqi '(^|[[:space:]/])gh[[:space:]]+api' && printf '%s' "$cmd" | grep -Eqi 'visibility' && printf '%s' "$cmd" | grep -Eqi 'public'; then
  deny 'PUBLIC_API_DENIED: gh api visibility public。正本: ~/Data/obsidian/Preferences/absolute-rules.md ②・~/Data/obsidian/Preferences/git-workflow.md'
fi
if printf '%s' "$cmd" | grep -Eqi '(^|[[:space:]/])(curl|wget)' && printf '%s' "$cmd" | grep -Eqi 'api.github.com' && printf '%s' "$cmd" | grep -Eqi 'visibility' && printf '%s' "$cmd" | grep -Eqi 'public'; then
  deny 'PUBLIC_HTTP_DENIED: curl/wget api.github.com visibility public。正本: ~/Data/obsidian/Preferences/absolute-rules.md ②・~/Data/obsidian/Preferences/git-workflow.md'
fi

# R2 ワーカーのラッパーは run_in_background でだけ起動する（前面・& ・nohup は完了通知が来ない）
if printf '%s' "$cmd" | grep -Eq '(^|[;&|(]|nohup)[[:space:]]*[^[:space:]"'"'"']*(codex|claude)-exec\.sh[[:space:]]+--' && [ "$bg" != "true" ]; then
  deny 'WRAPPER_NOT_BACKGROUND: codex-exec.sh・claude-exec.sh は Bash ツールの run_in_background: true で起動する（シェルの & や nohup は不可＝完了通知が来ない）。正本: ~/Data/obsidian/Preferences/worker-role-prompts.md「起動形態の既定」・~/Data/obsidian/Decisions/2026-12-11-wrapper-launch-hook.md'
fi

exit 0
