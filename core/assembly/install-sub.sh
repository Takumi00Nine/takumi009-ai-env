#!/usr/bin/env bash
# サブ環境用インストーラ: install-main.sh と同じ symlink 方式だが、
# 「私的パッチが無い（Vault実体・秘匿設定が無い）」サブ機前提の差分を追加する。
#
# サブ前提の差分:
#   1. Vault骨格の配置: $HOME/Data/obsidian が無ければ、このリポジトリの
#      ai-brain/data/vault-public/ の中身をそのままコピーして作る（サブのVault＝publicスナップショット
#      ＋空骨格。既に存在する場合は上書きしない＝private層を壊さないため）。
#   2. claude/・codex/ の symlink化は install-main.sh をそのまま呼び出して再利用する
#      （DRY。ロジックの二重管理を避ける）。bootstrap-vault.sh 側は「存在するファイルだけ
#      必読リストに載せる」よう既に改修済みのため、Personal/profile-personal.md 等が
#      無いサブ機でも「見つかりません」を連発しない（2026-07-08 設計判断）。
#   3. 週次メンテナンスランナー（maintenance.sh）・バックアップLaunchAgentは
#      インストールしない（メイン専用機能）。install-backup.sh・install-maintenance.sh
#      は本スクリプトから一切呼び出さない。install-main.sh へ委譲する際に
#      `--sub-delegate` を付けてskipさせる。
#   4. サブ専用の定期更新LaunchAgent（旧com.takumi009.update-sub・1日2回=09:00/13:00の
#      無人自動pull）は2026-07-23 本人決定で廃止した。代わりにSessionStartフック
#      （core/assembly/check-sub-update.sh）がセッション起動のたびに未反映コミットの
#      有無を実測し、あれば `core/assembly/update-sub.sh` の手動実行を案内する運用へ
#      置き換えた（本人が能動的に実行する）。よって本スクリプトは**LaunchAgentを
#      一切設置しない**（旧ラベルの移行/撤去処理も無い＝本人指示: 実機のサブ機は
#      本スクリプトを一度も適用したことが無く、既設のLaunchAgentが存在しないため
#      移行処理自体が不要）。
#   5. 機役割の宣言は本人が行う（2026-07-24 リーダー裁定・Codex一次レビュー指摘
#      Major対応の設計を2026-09-07に配役表-能力軸整理-設計へ引き継いだ）。
#      core/assembly/check-sub-update.sh・core/assembly/update-sub.sh は配役表の能力軸
#      `machine_role`が「sub」と解決できることを積極的な証明として要求する
#      fail-closed方式（旧方式＝Vaultのprivate層専用ファイルの「不在」による
#      判定は、メイン機で私的パッチが未適用/復旧中等の理由で一時的にファイルが
#      欠けていると誤ってサブ扱いされ、案内どおりupdate-sub.shを実行すると
#      メインVaultの`Preferences/`が`rsync --delete`で上書き削除される事故に
#      なり得た）。本スクリプトは実体プロファイルの中身を編集しない（FR-15＝
#      実体を編集するのは本人だけ。⚠️ 実体が無ければ内部で呼ぶinstall-main.sh
#      のP1機構がconfig/profile.md.sampleから新規作成することはあるが、
#      既にある実体を書き換えることは無い）。`machine_role`が「sub」でなければ、
#      何も変えずに止まって書き方を示す（2026-12-26 本人了承）。
#
# 使い方:
#   core/assembly/install-sub.sh                   # 実行（Vault骨格配置 + claude/codex symlink化）
#   core/assembly/install-sub.sh --dry-run         # 計画だけ表示（何もしない）
#   core/assembly/install-sub.sh --with-dotfiles   # 上記に加え、dotfiles（部品・下請け）も導入する
#   core/assembly/install-sub.sh --check-profile   # 副作用ゼロの検査（実行せずプロファイル状態だけ見る）
#   core/assembly/install-sub.sh --select ai-brain,core   # 置く機能を選ぶ（install-main.sh へ委譲・保存される・all＝全部入り）
#
# --with-dotfiles は install-main.sh へそのまま委譲する（実装の二重管理を避ける。
# install-main.sh側の挙動＝相談資料§3-5「dotfilesは独立のまま部品として下請け」）。
#
# --check-profile（install-main.sh の検査口をサブ機からも直接叩けるようにする
# 転送・2026-09-02追加）: install-main.sh 側が副作用ゼロで自身exitする契約
# （check_profile_cmd()＝resolve 結果を1行返す）のため、本スクリプト側でも検査
# モードのときはstep1（Vault骨格配置）を行わず、委譲呼び出しの直後に
# install-main.shの終了コードをそのまま返して即終了する＝step3・4（案内ログ）
# へは一切進まない。出力契約（stdout 1行目＝resolve 行）を壊さない
# よう、本スクリプト自身のログもこのモードでは出さない。
# 受け付ける引数は上記4つだけ（旧・リーダー配役の対話フラグと schema 版数の
# 印字フラグは 2026-09-19 に install-main.sh 側ごと退役＝転送しない）。
#
# Local config files on a sub machine (moved from README "Sub environment" 2026-09-19):
# The sub environment is self-contained with just the base package and does not install the private patch (it also has no edit permission = pull only). As with the main environment, `models.conf` has no auto-copy — copy `team/data/models.conf.sample` yourself before running `install-sub.sh`.
# `profile.md` is auto-copied from `team/data/profile.md.sample` on first run if it doesn't exist yet (same mechanism as the main environment, since `install-sub.sh` calls `install-main.sh` internally) — but for a sub machine you should copy it yourself first anyway, so you can edit `machine_role` to `value=sub` (and `role.leader` if this machine plays a different leader) before the installer runs.
# The role-update flow after install (SessionStart notice → manual `core/assembly/update-sub.sh`) is described at the top of core/assembly/check-sub-update.sh and core/assembly/update-sub.sh.
#
# 注意: インストール系スクリプトはユーザーが内容を確認したうえで実行する（自動実行しない）。

set -euo pipefail

# repo ルートは実体の位置から導く＝本スクリプトが symlink 経由で起動されてもリンクを辿って repo の中を指す。
_self="${BASH_SOURCE[0]}"
while [ -L "$_self" ]; do
  _dir="$(cd "$(dirname "$_self")" && pwd)"
  _self="$(readlink "$_self")"
  case "$_self" in /*) ;; *) _self="$_dir/$_self" ;; esac
done
DIR="$(cd "$(dirname "$_self")/../.." && pwd)"
: "${VAULT:=$HOME/Data/obsidian}"
# 配役表-能力軸整理-設計-2026-09-07.md §5.1: step 0b が参照する
# だけの既定値。install-main.sh も同じ既定値を自分で宣言しており両者は
# 同じパスへ解決するため、export はしない（本人が環境変数で上書きした
# 場合も両者が等しく見る）。
: "${AIENV_LOCAL_PROFILE_PATH:=$HOME/.config/takumi009-ai-env/profile.md}"
# 注意: 本スクリプト自身はLaunchAgentを一切設置しないためlaunchctlを直接
# 呼び出さない（2026-07-23廃止のサブ専用定期更新LaunchAgentの設置処理を撤去済み）。
# 呼び出し側が既存テストとの互換のため SKIP_LAUNCHCTL=1 を渡すことがあるが、
# 本スクリプトはこれを参照しない（委譲先の install-main.sh は同名の環境変数を
# 別目的＝週次drift通知LaunchAgent向けに宣言だけしているが未使用。実launchdへは
# 触れない）。

DRY_RUN=0
WITH_DOTFILES=0
CHECK_PROFILE=0
SELECT_ARG=""
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --with-dotfiles) WITH_DOTFILES=1 ;;
    # 2026-09-02追加: install-main.sh の検査口（副作用ゼロ）をサブ機からも
    # 直接叩けるようにする転送（check-drift.sh ⑧・README の検査手順が使う）。
    --check-profile) CHECK_PROFILE=1 ;;
    # v1.2 選択（置く機能）＝そのまま install-main.sh へ渡す（検査・保存は委譲先と台帳ツール）。
    --select)
      if [ $# -lt 2 ] || [ -z "$2" ]; then
        echo "--select には機能名のカンマ区切りか all が必要です" >&2
        exit 1
      fi
      SELECT_ARG="$2"
      shift
      ;;
    *) echo "unknown option: $1" >&2; exit 1 ;;
  esac
  shift
done

log() { echo "[install-sub] $*"; }
warn() { echo "[install-sub] WARN: $*" >&2; }
fail() { echo "[install-sub] FAIL: $*" >&2; exit 1; }

[ -d "$DIR/ai-brain/data/vault-public" ] || fail "リポジトリに ai-brain/data/vault-public/ が見つかりません（checkout破損の可能性）: $DIR/ai-brain/data/vault-public"
[ -x "$DIR/core/assembly/install-main.sh" ] || fail "install-main.sh が見つかりません（checkout破損の可能性）: $DIR/core/assembly/install-main.sh"

# --- 0. 選択の検査（v1.2 設計 §3.1＝不正な選択は何も変えずに止まる）。Vault骨格の配置より前に、
#        台帳ツールの保存しない検証口で値だけを見る（保存と配置は委譲先の install-main.sh）。 ---
if [ -n "$SELECT_ARG" ]; then
  if ! _select_err="$(bash "$DIR/core/assembly/ledger-tool.sh" select --check "$SELECT_ARG" 2>&1 >/dev/null)"; then
    fail "選択を受け付けられません。何も変えていません（${_select_err:-台帳ツールの検証口が失敗}）"
  fi
fi

# --- 0b. サブ機と宣言されていなければ、何も変えずに止まる（雛形はメイン機の値＝書き換え忘れると
#         メイン機として動いてしまうため）。検査モードは宣言前にも使うので止めない。 ---
if [ "$CHECK_PROFILE" != "1" ]; then
  _resolved="$(python3 "$DIR/team/executor/profile_resolve.py" resolve "$AIENV_LOCAL_PROFILE_PATH" \
    --agents-dir "$DIR/team/rules/agents" 2>/dev/null)" || _resolved=""
  case "$_resolved" in
    *MACHINE_ROLE:sub*) ;;
    *) fail "この Mac は 2 台目（サブ機）と設定されていません。何も変えていません。${AIENV_LOCAL_PROFILE_PATH} の machine_role の行を「machine_role: configured value=sub」にしてから、もう一度実行してください（検査＝core/assembly/install-sub.sh --check-profile。models.conf が無いときも同じ表示になります）" ;;
  esac
fi

# --- 1. Vault骨格の配置（$VAULT が無い時だけ。既存Vaultは上書きしない） ---
# ⚠️ --check-profile 検査モードでは一切進まない（2026-09-02追加）。検査は
# 副作用ゼロの契約（install-main.sh 4.2-e）であり、Vault骨格配置はその契約を
# 破る副作用そのものなので、検査モードのときはこのstepごとskipする。
if [ "$CHECK_PROFILE" = "1" ]; then
  :
elif [ -e "$VAULT" ]; then
  log "VAULT は既に存在するため骨格配置はskipします（既存を壊さない）: $VAULT"
else
  if [ "$DRY_RUN" = "1" ]; then
    log "[dry-run] would copy: $DIR/ai-brain/data/vault-public/ -> $VAULT/"
  else
    mkdir -p "$(dirname "$VAULT")"
    cp -R "$DIR/ai-brain/data/vault-public/" "$VAULT/"
    log "copied: $DIR/ai-brain/data/vault-public/ -> $VAULT/ （publicスナップショット＋空骨格）"
  fi
fi

# --- 2. claude/・codex/ の symlink化・config.toml生成（＋--with-dotfiles）は
#        install-main.sh に委譲 ---
# 注意: bash 3.2（macOSシステムbash）は「空配列を "${arr[@]}" 展開」すると
# set -u 下で unbound variable になる既知の制限がある（bash 4.4で修正済みだが
# macOSは3.2のまま）。"${arr[@]+"${arr[@]}"}" の形で回避する（実測確認済み）。
# ⚠️ --check-profile モードでは、この見出しログ自体を出さない
# （install-main.sh 側の「stdout 1行目＝resolve 行」の出力契約を、本スクリプト側の
# 前置きログで壊さないため）。
[ "$CHECK_PROFILE" != "1" ] && log "Claude Code・Codex のライブ位置への配置は install-main.sh に委譲します"
main_args=(--sub-delegate)
[ "$DRY_RUN" = "1" ] && main_args+=(--dry-run)
[ "$WITH_DOTFILES" = "1" ] && main_args+=(--with-dotfiles)
[ "$CHECK_PROFILE" = "1" ] && main_args+=(--check-profile)
[ -n "$SELECT_ARG" ] && main_args+=(--select "$SELECT_ARG")
# ⚠️ 裸の呼び出しで`set -e`に任せると、install-main.sh側が設計書S4等の
# 「他の処理は完走させたうえで最終的に非0」を意図した終了コードを返した
# 場合でも、install-sub.shはここで即座に終了してしまい、後続のstep3・4
# （案内ログ）が一切実行されない（2026-09-01 Codex
# 差分レビュー指摘・MAJOR対応）。install-main.shの終了
# コードもinstall-sub.sh自身の"AIENV_DEFERRED_EXIT_CODE"として引き継ぎ、
# 後続処理を完走させてからスクリプト末尾で反映する。
AIENV_MAIN_DELEGATE_RC=0
"$DIR/core/assembly/install-main.sh" "${main_args[@]+"${main_args[@]}"}" || AIENV_MAIN_DELEGATE_RC=$?

# --- --check-profile モードはここで終了する（副作用ゼロの検査口・2026-09-02追加）---
# install-main.sh 側の check_profile_cmd() は自身で完結してexitする契約
# （検査結果をそのまま返す）。install-sub.sh側はstep3・4（案内ログ）へは一切進まず、委譲先の終了コードを
# そのまま返す。
if [ "$CHECK_PROFILE" = "1" ]; then
  exit "$AIENV_MAIN_DELEGATE_RC"
fi

# --- 3. メイン専用のLaunchAgent類は意図的にインストールしない ---
log "（メイン専用機能＝backup-vault・maintenance等のLaunchAgentはインストールしていません）"
log "使用率を表示するなら、続けて実行してください: $DIR/usage/assembly/install-usage-fetch.sh"

# --- 4. サブ専用の定期更新LaunchAgentも意図的にインストールしない ---
# 2026-07-23 本人決定でサブの定期自動pull運用（旧com.takumi009.update-sub）を
# 廃止した（詳細は本ファイル冒頭のコメント参照）。実機のサブ機は本スクリプトを
# 一度も適用したことが無く、既設のLaunchAgentが存在しないため、旧ラベルの
# bootout/plist削除といった移行処理は不要（本人指示・2026-07-23）。単に設置しない
# だけでよい。
log "（サブ専用の定期更新LaunchAgentも廃止済みのためインストールしていません＝core/assembly/check-sub-update.shのSessionStartフックに置き換え済み）"

if [ "$DRY_RUN" = "1" ]; then
  log "[dry-run] 完了。実際の変更は一切行っていません。"
else
  if [ "$AIENV_MAIN_DELEGATE_RC" != "0" ]; then
    warn "install-main.sh への委譲が非0終了しました（詳細は上記のinstall-mainログを参照）。案内ログの出力は完了しましたが、全体としては非0終了します。"
  else
    log "done."
  fi
fi
if [ "$AIENV_MAIN_DELEGATE_RC" != "0" ]; then
  exit "$AIENV_MAIN_DELEGATE_RC"
fi
