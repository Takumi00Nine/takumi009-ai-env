#!/usr/bin/env bash
# モードごとの決まりと必読ノートの全文を渡すフック・切り替えコマンド・発言時の思い出しの受入テスト。
# 実 HOME・実 Vault には触れない（HOME と Vault を一時フォルダにする）。
# 実行: bash tests/test-mode-notes.sh

set -uo pipefail
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE="$REPO_ROOT/core/connect/claude-code/session-start-compose.sh"
MODE="$REPO_ROOT/team/executor/session_mode.py"
REMIND="$REPO_ROOT/team/connect/claude-code/mode-remind.sh"
STATUS="$REPO_ROOT/team/connect/claude-code/profile-status.sh"

PASS=0; FAIL=0
check() { # <名前> <期待> <実際>
  if [ "$2" = "$3" ]; then PASS=$((PASS+1)); echo "  ok - $1"
  else FAIL=$((FAIL+1)); echo "  NG - $1（期待: $2 / 実際: $3）"; fi
}
has() { # <名前> <本文> <含むはずの文字列>
  case "$2" in *"$3"*) check "$1" 1 1 ;; *) check "$1" "$3" "含まれない" ;; esac
}

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
export HOME="$WORK/home" BOOTSTRAP_VAULT="$WORK/vault"
unset CLAUDE_CODE_SESSION_ID CODEX_THREAD_ID AIENV_SESSION_MODE_DIR AIENV_LOCAL_PROFILE_PATH AIENV_MUST_READ_PART_CHARS
unset BOOTSTRAP_TEAMS_DIR AIENV_CODEX_WORKER AIENV_CODEX_PROJECT_LEADER BOOTSTRAP_ENABLE_LOCAL_PROFILE
PROFILE="$HOME/.config/takumi009-ai-env/profile.md"
mkdir -p "$(dirname "$PROFILE")" "$BOOTSTRAP_VAULT/Preferences" "$BOOTSTRAP_VAULT/Personal" "$WORK/parts"
sed 's/value=team$/value=lean/' "$REPO_ROOT/team/data/profile.md.sample" > "$PROFILE"
cp "$REPO_ROOT/team/data/models.conf.sample" "$(dirname "$PROFILE")/models.conf"
unset AIENV_MODEL_DEFS_FILE
python3 - "$BOOTSTRAP_VAULT" <<'PY'
import pathlib, sys
for note in ("Preferences/absolute-rules", "Preferences/core-conduct", "Preferences/core-workflow", "Preferences/mac-leader",
             "Personal/profile-personal", "Preferences/vault-operation",
             "Preferences/worker-use", "Preferences/mode-solo", "Preferences/mode-lean", "Preferences/mode-team"):
    name = note.split("/")[1]
    (pathlib.Path(sys.argv[1]) / f"{note}.md").write_text(
        "".join(f"{name}-{i} 決まりの文 🧭 {'あ' * 60}\n" for i in range(80)))
PY

# parts <session> <source> [追加の JSON] … 登録された 8 枠を全部流し、出力を $WORK/parts/ に置く（毎回上書き）
parts() {
  local k
  for k in 1 2 3 4 5 6 7 8; do
    printf '{"session_id":"%s","source":"%s"%s}' "$1" "$2" "${3:-}" \
      | bash "$COMPOSE" --part "$k" 8 > "$WORK/parts/$k" 2>/dev/null
  done
}
size() { cat "$WORK"/parts/* | wc -c | tr -d ' '; }
# whole <モード|none> … 渡った分だけから、共通 5 つ＋そのモードのノートの全行が順に復元できるか（ほかのモードは入らない）
whole() {
  python3 - "$WORK/parts" "$BOOTSTRAP_VAULT" "$1" <<'PY'
import json, pathlib, sys
parts, vault, mode = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]), sys.argv[3]
texts = [json.loads(p.read_text())["hookSpecificOutput"]["additionalContext"]
         for p in sorted(parts.iterdir()) if p.stat().st_size]
if any(len(t.encode("utf-16-le")) // 2 >= 10000 for t in texts):
    sys.exit(print("上限超え"))
lines = [l for t in texts for l in t.split("\n") if "決まりの文" in l]
names = ["Preferences/absolute-rules", "Preferences/core-conduct", "Preferences/core-workflow", "Preferences/mac-leader",
         "Personal/profile-personal", "Preferences/vault-operation"]
names += [f"Preferences/mode-{mode}"] if mode != "none" else []
names += ["Preferences/worker-use"] if mode in ("lean", "team") else []
want = [l for n in names for l in (vault / f"{n}.md").read_text().splitlines()]
print("ok" if lines == want else "不一致")
PY
}

echo "=== 会話の始まり・要約の後に、共通の必読と今のモードの全文が渡る ==="
check "配役表のモードを読む" lean "$(python3 "$MODE" current --session s1)"
parts s1 startup; check "開始時（軽量）" ok "$(whole lean)"
for m in solo team; do
  python3 "$MODE" switch "$m" --session "s-$m" > "$WORK/switch"
  check "切り替えで $m の全文が出る" 80 "$(grep -c "^mode-$m-" "$WORK/switch")"
  want=0; [ "$m" = team ] && want=80
  check "ワーカーを使うときのノートは $m で $want 行" "$want" "$(grep -c "^worker-use-" "$WORK/switch")"
  parts "s-$m" compact; check "要約の後（$m に切り替え済み）" ok "$(whole "$m")"
done
parts s1 clear; check "別の会話には持ち越さない" ok "$(whole lean)"
has "要約の後の開幕表示も切り替え後のモード" "$(printf '{"session_id":"s-solo"}' | bash "$STATUS")" "現在＝単独モード"

echo "=== 渡さない場合 ==="
parts s1 resume; check "会話の再開では渡さない" 0 "$(size)"
parts s1 startup ',"agent_type":"implementer"'; check "ワーカーには渡さない" 0 "$(size)"

echo "=== 欠け・読めない・枠不足を知らせる ==="
mv "$BOOTSTRAP_VAULT/Preferences/mode-lean.md" "$WORK/kept.md"
parts s1 startup; has "モードのノートの不足を知らせる" "$(cat "$WORK/parts/1")" "必読が 1 件不足"
python3 "$MODE" switch lean --session s-solo >/dev/null 2>&1; check "ノートが無ければ切り替えは失敗" 1 "$?"
check "失敗した切り替えは前のモードのまま" solo "$(python3 "$MODE" current --session s-solo)"
mv "$WORK/kept.md" "$BOOTSTRAP_VAULT/Preferences/mode-lean.md"
export AIENV_MUST_READ_PART_CHARS=1000
parts s1 startup; has "枠が足りないことを知らせる" "$(cat "$WORK/parts/1")" "渡す枠が足りず"
unset AIENV_MUST_READ_PART_CHARS
mv "$PROFILE" "$WORK/profile.md"
parts s1 startup; check "モードが読めなければ共通だけ" ok "$(whole none)"
has "本人に確かめるよう知らせる" "$(cat "$WORK/parts/1")" "モードが読めない"
mv "$WORK/profile.md" "$PROFILE"

echo "=== Codex のリーダーにも今のモードの全文が渡る ==="
codex="$(printf '{"session_id":"s-team","source":"compact"}' | bash "$REPO_ROOT/team/connect/codex/session-start-read.sh")"
has "8ファイルそろう" "$codex" "必読8ファイル＝全文注入済み（8/8）"
has "切り替え後のモードのノート" "$codex" "mode-team-79"

echo "=== 発言時の思い出し ==="
say() { jq -n --arg p "$1" '{session_id: "s1", prompt: $p}' | bash "$REMIND"; }
has "今と違うモード名" "$(say 'ここからチームモードで進めて')" "session_mode.py switch"
check "今と同じモード名" "" "$(say '軽量モードのままでいいよ')"
check "モードの話でない" "" "$(say 'チームの人数を教えて')"

echo "=== 一覧と登録がそろっている ==="
check "必読の一覧が3か所で同じ" ok "$(python3 - "$REPO_ROOT" <<'PY'
import re, sys
sys.dont_write_bytecode = True
root = sys.argv[1]
sys.path.insert(0, root + "/ai-brain/executor")
import must_read, vault_inventory
shell = re.search(r"\nFILES=\((.*?)\n\)", open(root + "/ai-brain/executor/bootstrap-vault.sh").read(), re.S).group(1)
same = list(must_read.NOTES) == re.findall(r'"([^"]+)"', shell) == vault_inventory.BOOTSTRAP_FILES
print("ok" if same and list(must_read.MODE_NOTES.values()) == vault_inventory.MODE_NOTES and must_read.WORKER_USE_NOTE == vault_inventory.WORKER_USE_NOTE else "不一致")
PY
)"
check "雛形に 8 枠が登録されている" "1 2 3 4 5 6 7 8" \
  "$(jq -r '.hooks.SessionStart[].hooks[].command' "$REPO_ROOT/core/assembly/settings.json" | sed -n 's/.*--part \([0-9]*\) 8$/\1/p' | paste -sd' ' -)"

echo "=== summary: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
