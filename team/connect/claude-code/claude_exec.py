#!/usr/bin/env python3
"""claude_exec.py — team/connect/claude-code/claude-exec.sh が使うJSON処理部分（設計
ラッパー起動-設計-v1.1.1.md §2・D-1）。

子環境のキー列挙・職種ごとの `--settings` 組み立て・失敗分類・
`invocation` 行の生成と排他追記を担う。判定式はここへ1箇所だけ持ち、
Bash側（team/connect/claude-code/claude-exec.sh）へ複製しない。

外部ライブラリに依存しない（標準ライブラリのみ）。

サブコマンド:
  env-keys
      現在の環境（os.environ）のうち ^ANTHROPIC_/^AWS_/^CLAUDE_CODE_ に
      一致するキー名を、FR-8の固定1キー（CLAUDE_CODE_WRAPPER_BIN）を除いて
      NUL区切りで標準出力する（値は出さない＝FR-15）。

  child-settings --src <path> --role <職種> --child-cwd <絶対パス> --agents-dir <dir> --must-read <path>
      (1)親から抽出する層 + 要約を始める長さ（env）+ 必読の全文を渡す層（SessionStart）+ カナリア（SessionEnd）を組んだ `--settings` インラインJSONを
      標準出力する。抽出元が読めない／解析できない／(1)が0command／要約を始める長さが無いなら
      非0で終わる（呼び出し側はexit 8にする＝F3）。

  classify --raw <path> [--timed-out]
      子の標準出力（--output-format json）ファイルを読み、FR-19の分類器
      （§2.8）にかける。REASON_CODE/EXIT_CODE/SESSION_ID の3行
      （KEY\\tVALUE）を標準出力する。⑤その他のときはresultの全文を標準
      エラーへ1行出す（AC-19b⑤）。

  log-append --log <path> --invocation-id <id> --task-id <id> --role <role>
      --candidate-def <def> --exit-code <n> --reason-code <code|->
      --artifact-path <path> --child-session-id <sid|-> --child-cwd <cwd|->
      `type=invocation` の1行をJSON Linesで`fcntl.flock`排他のうえ追記する
      （FR-18・AC-21）。キーはちょうど11個。
"""

from __future__ import annotations

import argparse
import fcntl
import json
import os
import re
import shlex
import sys
from datetime import datetime, timezone

# --- env-keys ---------------------------------------------------------

_PREFIX_RE = re.compile(r"^(ANTHROPIC_|AWS_|CLAUDE_CODE_)")
_WRAPPER_BIN_KEY = "CLAUDE_CODE_WRAPPER_BIN"


def cmd_env_keys(_args: argparse.Namespace) -> int:
    keys = sorted(
        k for k in os.environ if _PREFIX_RE.match(k) and k != _WRAPPER_BIN_KEY
    )
    out = "\0".join(keys)
    if keys:
        out += "\0"
    sys.stdout.write(out)
    return 0


# --- child-settings -----------------------------------------------------

# 必読の全文を分けて渡す枠の数（1 つ 1 万字の上限のため）。足りなければ渡した文の見出しに警告が出る。
_MUST_READ_SLOTS = 3

# リーダー専用の編集ゲートを子へ継承しない。
_LEADER_ONLY_MARKERS = ("delegation-gate-v2.sh",)


def _filter_pretooluse(entries: list) -> list:
    """(1) 親から抽出する層。command単位でリーダー専用を除き、0本になった
    エントリはエントリごと落とす（DR1-m5）。"""
    kept_entries = []
    for entry in entries:
        if not isinstance(entry, dict):
            continue
        hooks = entry.get("hooks")
        if not isinstance(hooks, list):
            continue
        kept_hooks = [
            h
            for h in hooks
            if isinstance(h, dict)
            and not any(
                marker in (h.get("command") or "") for marker in _LEADER_ONLY_MARKERS
            )
        ]
        if kept_hooks:
            new_entry = dict(entry)
            new_entry["hooks"] = kept_hooks
            kept_entries.append(new_entry)
    return kept_entries


def cmd_child_settings(args: argparse.Namespace) -> int:
    try:
        with open(args.src, "r", encoding="utf-8") as f:
            src = json.load(f)
    except (OSError, ValueError) as exc:
        sys.stderr.write(f"CHILD_SETTINGS_SRC_UNREADABLE: {exc}\n")
        return 1

    hooks = src.get("hooks") if isinstance(src, dict) else None
    pretooluse = hooks.get("PreToolUse") if isinstance(hooks, dict) else None
    if not isinstance(pretooluse, list):
        pretooluse = []

    layer1 = _filter_pretooluse(pretooluse)
    if not layer1:
        sys.stderr.write("CHILD_SETTINGS_LAYER1_EMPTY: (1)の柵が0本です\n")
        return 1

    combined = list(layer1)

    canary_path = os.path.join(args.child_cwd, ".claude-exec-hooks-alive")
    # シェル側で展開させない（パスをそのままcommandに埋め込む＝設計§2.5(3)）。
    canary_command = ': > "{}"'.format(canary_path.replace('"', '\\"'))

    # 子は本人の設定も親の環境変数も受け継がないので、要約を始める長さをここで渡す。
    env = src.get("env")
    window = env.get("AIENV_WORKER_COMPACT_WINDOW") if isinstance(env, dict) else None
    if not isinstance(window, str) or not window.isdigit():
        sys.stderr.write("CHILD_SETTINGS_COMPACT_WINDOW_MISSING: AIENV_WORKER_COMPACT_WINDOW\n")
        return 1

    result = {
        "env": {"CLAUDE_CODE_AUTO_COMPACT_WINDOW": window},
        "hooks": {
            "PreToolUse": combined,
            # 再開（resume）では渡さない＝本文が会話に残っている。要約の後は渡し直す。
            "SessionStart": [
                {
                    "matcher": "startup|clear|compact",
                    "hooks": [
                        {
                            "type": "command",
                            "command": shlex.join(
                                ["python3", args.must_read, "part", str(k),
                                 str(_MUST_READ_SLOTS), "--role", args.role]
                            ),
                        }
                        for k in range(1, _MUST_READ_SLOTS + 1)
                    ],
                }
            ],
            "SessionEnd": [
                {
                    "hooks": [
                        {
                            "type": "command",
                            "command": canary_command,
                        }
                    ]
                }
            ],
        }
    }
    sys.stdout.write(json.dumps(result, ensure_ascii=False))
    return 0


# --- classify -------------------------------------------------------------


def _classify(parsed: object) -> tuple[str | None, int, str]:
    """FR-19（設計§2.8）の分類器本体。戻り値=(reason_code or None, exit_code,
    session_id)。"""
    if not isinstance(parsed, dict):
        return "other", 14, ""

    is_error = bool(parsed.get("is_error"))
    api_status = parsed.get("api_error_status")
    result_text = parsed.get("result")
    result_text = result_text if isinstance(result_text, str) else ""
    session_id = parsed.get("session_id")
    session_id = session_id if isinstance(session_id, str) else ""
    denials = parsed.get("permission_denials")

    if (
        is_error
        and api_status == 429
        and result_text.startswith("API Error: Request rejected (429)")
    ):
        return "limit_reached", 10, session_id

    if is_error and (
        api_status in (401, 403)
        or (
            api_status is None
            and (
                result_text.startswith("Not logged in")
                or result_text.startswith("Login expired")
            )
        )
    ):
        return "auth_failed", 11, session_id

    if is_error:
        sys.stderr.write(result_text + "\n")
        return "other", 14, session_id

    if isinstance(denials, list) and len(denials) > 0:
        return "permission_denied", 13, session_id

    return None, 0, session_id


def cmd_classify(args: argparse.Namespace) -> int:
    if args.timed_out:
        sys.stdout.write("REASON_CODE\ttimeout\n")
        sys.stdout.write("EXIT_CODE\t12\n")
        sys.stdout.write("SESSION_ID\t\n")
        return 0

    raw = None
    try:
        with open(args.raw, "r", encoding="utf-8") as f:
            raw = f.read()
    except OSError:
        raw = None

    parsed = None
    if raw is not None and raw.strip():
        try:
            parsed = json.loads(raw)
        except ValueError:
            parsed = None

    reason_code, exit_code, session_id = _classify(parsed)

    sys.stdout.write(f"REASON_CODE\t{reason_code or ''}\n")
    sys.stdout.write(f"EXIT_CODE\t{exit_code}\n")
    sys.stdout.write(f"SESSION_ID\t{session_id}\n")
    return 0


# --- log-append -------------------------------------------------------------

_INVOCATION_KEYS = (
    "ts",
    "type",
    "invocation_id",
    "task_id",
    "role",
    "candidate_def",
    "exit_code",
    "reason_code",
    "artifact_path",
    "child_session_id",
    "child_cwd",
)


def _null_if_placeholder(value: str | None) -> str | None:
    if value is None or value in ("", "-"):
        return None
    return value


def cmd_log_append(args: argparse.Namespace) -> int:
    now = datetime.now(timezone.utc)
    ts = now.strftime("%Y-%m-%dT%H:%M:%S.") + f"{now.microsecond // 1000:03d}Z"

    record = {
        "ts": ts,
        "type": "invocation",
        "invocation_id": args.invocation_id,
        "task_id": args.task_id,
        "role": args.role,
        "candidate_def": args.candidate_def,
        "exit_code": int(args.exit_code),
        "reason_code": _null_if_placeholder(args.reason_code),
        "artifact_path": args.artifact_path,
        "child_session_id": _null_if_placeholder(args.child_session_id),
        "child_cwd": _null_if_placeholder(args.child_cwd),
    }
    # キーはちょうど11個（AC-21①）。`python3 -O` でも消えないよう assert では
    # なく明示の分岐にする（DR1-m4）。
    if set(record.keys()) != set(_INVOCATION_KEYS):
        raise ValueError(
            f"invocation record keys mismatch: {sorted(record.keys())} != "
            f"{sorted(_INVOCATION_KEYS)}"
        )

    line = json.dumps(record, ensure_ascii=False) + "\n"

    log_dir = os.path.dirname(args.log)
    if log_dir:
        os.makedirs(log_dir, exist_ok=True)

    with open(args.log, "a", encoding="utf-8") as f:
        fcntl.flock(f.fileno(), fcntl.LOCK_EX)
        try:
            f.write(line)
            f.flush()
        finally:
            fcntl.flock(f.fileno(), fcntl.LOCK_UN)
    return 0


# --- CLI --------------------------------------------------------------------


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(prog="claude_exec.py")
    sub = parser.add_subparsers(dest="cmd", required=True)

    sub.add_parser("env-keys")

    p_child_settings = sub.add_parser("child-settings")
    p_child_settings.add_argument("--src", required=True)
    p_child_settings.add_argument("--role", required=True)
    p_child_settings.add_argument("--child-cwd", required=True)
    p_child_settings.add_argument("--agents-dir", required=True)
    p_child_settings.add_argument("--must-read", required=True)

    p_classify = sub.add_parser("classify")
    p_classify.add_argument("--raw", required=True)
    p_classify.add_argument("--timed-out", action="store_true")

    p_log_append = sub.add_parser("log-append")
    p_log_append.add_argument("--log", required=True)
    p_log_append.add_argument("--invocation-id", required=True)
    p_log_append.add_argument("--task-id", required=True)
    p_log_append.add_argument("--role", required=True)
    p_log_append.add_argument("--candidate-def", required=True)
    p_log_append.add_argument("--exit-code", required=True)
    p_log_append.add_argument("--reason-code", default="")
    p_log_append.add_argument("--artifact-path", required=True)
    p_log_append.add_argument("--child-session-id", default="")
    p_log_append.add_argument("--child-cwd", default="")

    args = parser.parse_args(argv)

    if args.cmd == "env-keys":
        return cmd_env_keys(args)
    if args.cmd == "child-settings":
        return cmd_child_settings(args)
    if args.cmd == "classify":
        return cmd_classify(args)
    if args.cmd == "log-append":
        return cmd_log_append(args)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
