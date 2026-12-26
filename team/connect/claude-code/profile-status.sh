#!/bin/bash
# 配役表の状態（Team の SessionStart 寄与）: 開幕1行（🧭 モード行＋配役表セグメント）・行動則⑤・machine_role 保留行・
# ローカル実体プロファイルの警告を出す。
# 使い方: stdin＝hook JSON（session_id で、この会話の途中で切り替えたモードを引く）。
#   --slots   自分の全枠を 1 回で返す＝{"slots":{"opening":…,"directive5":…,"role-hold":…,"profile-warning":…}}
#             （空の枠は ""・文の末尾に改行を付けない。SessionStart の合成器が起動する形）
#   引数なし  空でない枠を枠順（opening・directive5・role-hold・profile-warning）に空行 1 つで連結し hook 形で返す
# 解決器の起動は preflight＋resolve の 1 組（python3 2 回）。
# 経緯＝[[Decisions/2026-09-19-ai-env-optimization-rulings]]

# ローカル実体プロファイル（正本＝各マシンの $HOME/.config/takumi009-ai-env/profile.md・repo 管理外）。
: "${BOOTSTRAP_ENABLE_LOCAL_PROFILE:=1}"
: "${AIENV_LOCAL_PROFILE_PATH:=$HOME/.config/takumi009-ai-env/profile.md}"
# 判定式の正本は解決器 profile_resolve.py の1箇所（同じ機能の実行器＝本寄与の実体位置からの相対）。
STATUS_SELF_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: "${PROFILE_RESOLVE_LIB:=$STATUS_SELF_DIR/../../executor/profile_resolve.py}"
# コア職種マニフェストの実体側入力。team/rules/agents。
: "${AIENV_AGENTS_DIR:=${STATUS_SELF_DIR%/*/*/*}/team/rules/agents}"

# 開幕1行（team_mode＝solo|lean|team|unknown）。builtin だけで書く（外部プロセスを起こさない）。
# 文面の正本＝Preferences/mode-{solo,lean,team}.md「開幕1行」（未確定の行は mac-leader.md §1）。
compose_team_mode_line() {   # $1 = solo|lean|team|unknown
  case "$1" in
    solo) TEAM_MODE_LINE='🧭 現在＝単独モード（リーダーが全工程を自分で行います。第三者検証はありません）。他のモード＝軽量／チーム。切り替えたいときは言ってください' ;;
    lean) TEAM_MODE_LINE='🧭 現在＝軽量モード（実装者と検証職を置き、適用工程ごとに1巡で回します）。他のモード＝単独／チーム。切り替えたいときは言ってください' ;;
    team) TEAM_MODE_LINE='🧭 現在＝チームモード（私はマックリーダーとして、案件ごとにプロジェクトリーダーを立ててワーカーのチームに任せ、全体の把握とあなたとの取り次ぎをします）。他のモード＝単独／軽量。切り替えたいときは言ってください' ;;
    *)    TEAM_MODE_LINE='🧭 現在＝モード未確定（配役表の team_mode が読めません）。委任の前に本人へ確認します。' ;;
  esac
}

# DIRECTIVE ⑤（オーケストレーター行動則）をモード別に組み立てる（先頭に「⑤ 」を含む）。
compose_team_mode_directive5() {   # $1 = solo|lean|team|unknown
  local note="今のモードのノート: ~/Data/obsidian/Preferences/mode-$1.md"
  case "$1" in lean|team) note="${note}・~/Data/obsidian/Preferences/worker-use.md" ;; esac
  [ "$1" = "unknown" ] && note="モードが読めない（どのモードで進めるかを本人に確かめる）"
  TEAM_MODE_DIRECTIVE5="⑤ team_mode=$1。${note}。本人がモードを変えたら、次の作業の前に実行する: python3 ~/Workspace/Tools/takumi009-ai-env/team/executor/session_mode.py switch <solo|lean|team>。正本: ~/Data/obsidian/Preferences/core-workflow.md §1・§2・§4・~/Data/obsidian/Preferences/mac-leader.md §2・~/Data/obsidian/Preferences/coding-delegation.md・~/Data/obsidian/Preferences/vault-operation.md"
}

# テスト専用: BOOTSTRAP_PRINT_TEAM_MODE_LINES_ONLY=1 なら開幕1行4本を1行1本で出して即終了する（本処理には進まない）。
if [ "${BOOTSTRAP_PRINT_TEAM_MODE_LINES_ONLY:-0}" = "1" ]; then
  for _tm_mode in solo lean team unknown; do
    compose_team_mode_line "$_tm_mode"
    printf '%s\n' "$TEAM_MODE_LINE"
  done
  exit 0
fi
# 未記入のまま残っていると壊れているのと同じ扱いにする印（T2-MINIMAL）。
# sample（team/data/profile.md.sample）は実値入りで配布するのでどのキーにも使わないが、安全弁として検出機構は維持する。
LOCAL_PROFILE_SENTINEL='<fill-in>'

# is_v2_resolve_output_well_formed <line> <exit_code> — resolve の出力が stdout 契約
# （固定順・既知フィールドのみ・単一行）どおりかを検査する。
# ⚠️ この regex は profile_resolve.py の do_resolve() が生成するフィールド集合と1対1。
# resolve() の出力へフィールドを足すときは同じコミットでここも更新すること。
is_v2_resolve_output_well_formed() {
  local s="$1" rc="$2"
  # 複数行（改行混入）は契約違反。
  [ "$(printf '%s' "$s" | wc -l | tr -d ' ')" = "0" ] || return 1
  # name は職種名（role.<name> の <name>）＝parser の KEY_RE と同じ文字集合。
  local name='[A-Za-z0-9_.-]+' code='[A-Za-z0-9_-]+' key='[A-Za-z0-9_.-]+' tab notab
  tab="$(printf '\t')"
  # ⚠️ POSIX ERE はブラケット式内で \t をタブへ解釈しない。実際のタブ文字を埋め込む。
  notab="[^${tab}]+"
  # ADVISORY はコロン区切りの補助情報を持つコードも読めるよう、1要素だけ code より広い。
  local adv_code="${code}(:${name}(:${name})?)?"
  case "$s" in
    OK"$tab"*)
      [ "$rc" = "0" ] || return 1
      # TEAM_MODE: は schema_version の直後・MACHINE_ROLE: はその直後で、どちらも必須（位置を一意にする）。
      local re="^OK${tab}schema_version=[0-9]+${tab}TEAM_MODE:(solo|lean|team|unknown)${tab}MACHINE_ROLE:(main|sub|unknown|unavailable)(${tab}VACANT:${name}(,${name})*)?(${tab}VACANT_REASON:${name}=${code}(,${name}=${code})*)?(${tab}VACANT_UNKNOWN:${name}(,${name})*)?(${tab}ADVISORY:${adv_code}(,${adv_code})*)?(${tab}UNKNOWN_EXTRA:${key}(,${key})*)?\$"
      [[ "$s" =~ $re ]]
      ;;
    MINIMAL"$tab"*)
      [ "$rc" = "1" ] || return 1
      # 理由部分にタブを含めない＝コード・理由の2フィールドだけに限定する。
      local re="^MINIMAL${tab}[A-Za-z0-9_-]+${tab}${notab}\$"
      [[ "$s" =~ $re ]]
      ;;
    *)
      return 1
      ;;
  esac
}

# resolve_local_profile <path> — 実体を解決する（symlink拒否／存在確認→preflight→resolve）。
# 標準出力へタブ区切り1行:
#   MINIMAL\t<コード>\t<理由>          … 最小能力+⚠️（schema_version 無し・旧版は T4-LEGACY としてここに含まれる）
#   OK\t<解決値>[\tVACANT:...][\tVACANT_REASON:...][\tVACANT_UNKNOWN:...][\tADVISORY:...][\tUNKNOWN_EXTRA:...]
resolve_local_profile() {
  local path="$1"
  [ -L "$path" ] && { printf 'MINIMAL\tSYMLINK\tsymlink: %s\n' "$path"; return; }
  [ -f "$path" ] || { printf 'MINIMAL\tT1\t実体ファイルが存在しません: %s\n' "$path"; return; }

  if [ ! -f "$PROFILE_RESOLVE_LIB" ]; then
    printf 'MINIMAL\tT10\tresolver本体が見つかりません: %s\n' "$PROFILE_RESOLVE_LIB"
    return
  fi

  local preflight_out preflight_rc=0
  preflight_out="$(python3 "$PROFILE_RESOLVE_LIB" preflight "$path" 2>/dev/null)"
  preflight_rc=$?
  if [ "$preflight_rc" != "0" ]; then
    if [ -n "$preflight_out" ]; then
      printf 'MINIMAL\t%s\n' "$preflight_out"
    else
      printf 'MINIMAL\tT10\tresolver本体の実行に失敗しました（preflight）\n'
    fi
    return
  fi

  local v2_out v2_rc=0
  v2_out="$(python3 "$PROFILE_RESOLVE_LIB" resolve "$path" \
    --agents-dir "$AIENV_AGENTS_DIR" 2>/dev/null)"
  v2_rc=$?
  if is_v2_resolve_output_well_formed "$v2_out" "$v2_rc"; then
    printf '%s\n' "$v2_out"
  else
    printf 'MINIMAL\tT10\tresolver本体の出力が契約違反です（resolve）\n'
  fi
}

SESSION_ID="$(cat 2>/dev/null | jq -r '.session_id // ""' 2>/dev/null)"

# ローカル実体プロファイル: 必読リストには載せない。解決の成否・schema_version・machine_role・照会コマンドは
# 🧭モード行の末尾セグメントへ織り込む。失敗時は「利用不可（区分）」を同じセグメントに出す（AI は最小能力として振る舞う）。
LOCAL_PROFILE_WARNING=""
profile_kind=""
machine_role=""
if [ "$BOOTSTRAP_ENABLE_LOCAL_PROFILE" = "1" ]; then
  profile_status="$(resolve_local_profile "$AIENV_LOCAL_PROFILE_PATH")"
  profile_kind="${profile_status%%$'\t'*}"
  profile_rest="${profile_status#*$'\t'}"
  profile_has_unknown_extra=0
  printf '%s' "$profile_status" | grep -q 'UNKNOWN_EXTRA:' && profile_has_unknown_extra=1

  # 警告＝コード＋取るべき行動1つ。
  if [ "$profile_kind" = "MINIMAL" ]; then
    profile_reason_code="${profile_rest%%$'\t'*}"
    profile_reason_msg="${profile_rest#*$'\t'}"
    if [ "$profile_reason_code" = "T11" ]; then
      LOCAL_PROFILE_WARNING="⚠️ ローカル実体プロファイル(${AIENV_LOCAL_PROFILE_PATH}): T11・認証情報らしいキー名あり。正本: ~/Data/obsidian/Preferences/absolute-rules.md ③・~/Data/obsidian/Preferences/core-workflow.md §7"
    else
      LOCAL_PROFILE_WARNING="⚠️ ローカル実体プロファイル(${AIENV_LOCAL_PROFILE_PATH}): 解決不能・code=${profile_reason_code}。正本: ~/Data/obsidian/Preferences/core-workflow.md §7・~/Data/obsidian/Preferences/role-vacancy.md"
    fi
  elif [ "$profile_has_unknown_extra" = "1" ]; then
    # 未知キーの「値」に秘密が書かれている可能性があるため、機械側の解決は有効でも AI 向けには最小能力として扱う。
    unknown_extra="${profile_status#*UNKNOWN_EXTRA:}"
    LOCAL_PROFILE_WARNING="⚠️ ローカル実体プロファイル: UNKNOWN_EXTRA=${unknown_extra}。正本: ~/Data/obsidian/Preferences/core-workflow.md §7・~/Data/obsidian/Preferences/role-vacancy.md"
  elif printf '%s' "$profile_status" | grep -q -E '(VACANT|VACANT_REASON|VACANT_UNKNOWN|ADVISORY):'; then
    # 配役の値そのものは再掲しないが、縮退・未確定の職種名と条件番号は必ず注入する（静かな失敗を防ぐ）。
    casting_note="$(printf '%s' "$profile_status" | sed -E 's/^OK\t//')"
    LOCAL_PROFILE_WARNING="ℹ️ 配役表の状態: ${casting_note}。正本: ~/Data/obsidian/Preferences/core-workflow.md §7・~/Data/obsidian/Preferences/role-vacancy.md"
  fi
fi

# TEAM_MODE: の取り出し（パラメータ展開だけ＝外部プロセスなし。$'\t' は command substitution を避けるため）。
tm_tab=$'\t'
tm_pat="${tm_tab}TEAM_MODE:"
team_mode=""
if [ "$profile_kind" = "OK" ] && [ "$profile_has_unknown_extra" = "0" ]; then
  tm_rest="${profile_status#*"$tm_pat"}"
  [ "$tm_rest" != "$profile_status" ] && team_mode="${tm_rest%%"$tm_tab"*}"
fi
case "$team_mode" in solo|lean|team) : ;; *) team_mode="unknown" ;; esac
# この会話の途中で切り替えた記録があれば、配役表の値より優先する（要約の後も今のモードを出す）。
recorded_mode="$(python3 "$STATUS_SELF_DIR/../../executor/session_mode.py" recorded --session "$SESSION_ID" 2>/dev/null)"
[ -n "$recorded_mode" ] && team_mode="$recorded_mode"
compose_team_mode_line "$team_mode"
compose_team_mode_directive5 "$team_mode"

# MACHINE_ROLE: も同じ形で取り出す。⚠️ unknown_extra は見ない（機構の分岐は既知キー部分だけを使う。
# 降格させると廃止キーが残る過渡状態のサブ機で④の誤警告が毎セッション出る）。
mr_tab=$'\t'
mr_pat="${mr_tab}MACHINE_ROLE:"
if [ "$profile_kind" = "OK" ]; then
  mr_rest="${profile_status#*"$mr_pat"}"
  [ "$mr_rest" != "$profile_status" ] && machine_role="${mr_rest%%"$mr_tab"*}"
fi
# main|sub|unavailable はそのまま通し、それ以外だけ unknown へ倒す（unavailable では保留行を出さない）。
case "$machine_role" in main|sub|unavailable) : ;; *) machine_role="unknown" ;; esac
MACHINE_ROLE_HOLD_LINE=""
[ "$machine_role" = "unknown" ] && MACHINE_ROLE_HOLD_LINE='⚠️ machine_role=unknown。正本: ~/Data/obsidian/Preferences/mac-leader.md §7'

# 🧭モード行の末尾セグメント（解決の成否・schema_version・machine_role・照会コマンド）。
# BOOTSTRAP_ENABLE_LOCAL_PROFILE=0 では解決を試みていないので付けない。
if [ "$BOOTSTRAP_ENABLE_LOCAL_PROFILE" = "1" ]; then
  if [ "$profile_kind" = "OK" ] && [ "$profile_has_unknown_extra" = "0" ]; then
    sv_tab=$'\t'
    sv_rest="${profile_status#*schema_version=}"
    schema_version_value="${sv_rest%%"$sv_tab"*}"
    TEAM_MODE_LINE="${TEAM_MODE_LINE}｜配役表＝OK schema_version=${schema_version_value} machine_role=${machine_role} 照会＝python3 ~/Workspace/Tools/takumi009-ai-env/team/connect/claude-code/role_candidates.py [--role <職種>]"
  else
    # 不在・symlink・validator 違反は区分コード（T1/SYMLINK/T5/…）、UNKNOWN_EXTRA は専用コード名（値は再掲しない）。
    profile_unresolved_code=""
    if [ "$profile_kind" = "MINIMAL" ]; then
      profile_unresolved_code="$profile_reason_code"
    elif [ "$profile_has_unknown_extra" = "1" ]; then
      profile_unresolved_code="UNKNOWN_EXTRA"
    fi
    TEAM_MODE_LINE="${TEAM_MODE_LINE}｜配役表＝利用不可（${profile_unresolved_code}）。正本: ~/Data/obsidian/Preferences/core-workflow.md §7・~/Data/obsidian/Preferences/role-vacancy.md"
  fi
fi

# 枠（末尾に改行を付けない）。opening＝転記指示＋🧭 行＋⚠️ 行／profile-warning＝見出し＋警告（警告が無ければ空）。
SLOT_OPENING="【開幕1行】正本: 今のモードのノート（⑤）
${TEAM_MODE_LINE}"
SLOT_PROFILE_WARNING="${LOCAL_PROFILE_WARNING:+【ローカル実体プロファイル】
$LOCAL_PROFILE_WARNING}"

if [ "${1:-}" = "--slots" ]; then
  jq -n --arg o "$SLOT_OPENING" --arg d "$TEAM_MODE_DIRECTIVE5" --arg r "$MACHINE_ROLE_HOLD_LINE" --arg p "$SLOT_PROFILE_WARNING" \
    '{slots: {opening: $o, directive5: $d, "role-hold": $r, "profile-warning": $p}}'
else
  jq -n --arg o "$SLOT_OPENING" --arg d "$TEAM_MODE_DIRECTIVE5" --arg r "$MACHINE_ROLE_HOLD_LINE" --arg p "$SLOT_PROFILE_WARNING" \
    '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: ([$o, $d, $r, $p] | map(select(. != "")) | join("\n\n"))}}'
fi
