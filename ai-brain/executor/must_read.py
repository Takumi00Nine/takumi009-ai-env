#!/usr/bin/env python3
"""必読ノートの全文を正本（Vault）から読んで渡す。決まりの文はここに書かない。

マックリーダー＝共通の必読 6 つ＋今のモードのノート（軽量とチームは、ワーカーを使うときのノートも）。プロジェクトリーダーとワーカー＝役ごとの一覧（role_notes）。
ツールの上限に収まる大きさに分ける。
使い方:
  must_read.py part K N --mode M   K 個目（全 N 枠）を SessionStart の hook 形で出す。分が無い枠は無出力
  must_read.py part K N --role R   同じ形で、役の必読を出す（R＝project_leader か職種名）
  must_read.py role-notes --role R 役の必読のパスを 1 行ずつ出す（起動コマンドが使う）
  must_read.py mode-note --mode M  そのモードで足すノートの全文をそのまま出す（切り替えコマンドが使う）
Codex の開始時フックは load()・load_role() を import して 1 つにまとめて渡す（Codex は上限を外せるため）。
環境変数: BOOTSTRAP_VAULT（Vault の場所）・AIENV_PREFERENCES_DIR（役の必読の置き場。既定は Vault の Preferences）・
  AIENV_MUST_READ_PART_CHARS（1 つの文字数の上限）
経緯＝[[Decisions/2026-12-26-mode-notes-and-boot-injection]]・[[Decisions/2026-12-26-role-notes-injection]]・[[Decisions/2026-12-26-split-must-read-by-role]]
"""
import argparse
import json
import os
import sys
from pathlib import Path

# bootstrap-vault.sh の FILES・vault_inventory.py の BOOTSTRAP_FILES と同じ集合（テストで突合）。
NOTES = (
    "Preferences/absolute-rules.md",
    "Preferences/core-conduct.md",
    "Preferences/core-workflow.md",
    "Preferences/mac-leader.md",
    "Personal/profile-personal.md",
    "Preferences/vault-operation.md",
)
# private 層＝サブ機に無くて正常。
LOCAL_ONLY = ("Personal/profile-personal.md",)
MODE_NOTES = {m: f"Preferences/mode-{m}.md" for m in ("solo", "lean", "team")}
# 単独ではワーカーを使わないので渡さない。
WORKER_USE_NOTE = "Preferences/worker-use.md"
WORKER_USE_MODES = ("lean", "team")
PROJECT_LEADER = "project_leader"
PROJECT_LEADER_NOTES = (
    "absolute-rules", "core-conduct", "core-workflow", "worker-use", "coding-delegation", "worker-role-prompts",
    "vault-operation", "codex-exec-worker", "session-handoff", "project-tasks-format", "mode-team",
)
WORKER_NOTES = ("absolute-rules", "core-worker")
# Claude Code は additionalContext が 1 つ 1 万字を超えると切る（実測）。見出しの分も含めて余裕を取る。
PART_CHARS = 9000


def vault():
    return Path(os.environ.get("BOOTSTRAP_VAULT") or Path.home() / "Data/obsidian")


def mode_notes(mode):
    """モードが変わると入れ替わるノート。読めないモードは空。"""
    if mode not in MODE_NOTES:
        return ()
    return (MODE_NOTES[mode],) + ((WORKER_USE_NOTE,) if mode in WORKER_USE_MODES else ())


def load(mode):
    """(ノート名, 本文 or None, 不足の理由) の一覧。モードが読めなければ共通だけ。"""
    return read(NOTES + mode_notes(mode))


def role_notes(role):
    """役の必読のパスの一覧。ワーカーは共通 2 つ＋自分の職種の 1 つ。"""
    names = PROJECT_LEADER_NOTES if role == PROJECT_LEADER else (*WORKER_NOTES, f"worker-role-{role}")
    base = Path(os.environ.get("AIENV_PREFERENCES_DIR") or vault() / "Preferences").expanduser()
    return [str(base / f"{name}.md") for name in names]


def load_role(role):
    return read(role_notes(role))


def read(notes):
    rows = []
    for note in notes:
        path = vault() / note
        try:
            with path.open(encoding="utf-8", newline="") as stream:
                body = stream.read()
            if not body.strip():
                raise ValueError("空ファイル")
            rows.append((note, body, ""))
        except FileNotFoundError as error:
            if note not in LOCAL_ONLY:
                rows.append((note, None, str(error)))
        except (OSError, UnicodeError, ValueError) as error:
            rows.append((note, None, str(error)))
    return rows


def width(text):
    """上限は UTF-16 の長さで数えられる（絵文字は 2）。"""
    return len(text.encode("utf-16-le")) // 2


def split(rows, limit):
    """行の途中で切らずに詰める。1 行が上限を超えるときだけ行の中で切る。"""
    parts, current = [], ""
    for note, body, reason in rows:
        path = vault() / note
        if body is None:
            chunks = [f"⚠️ 不足：{path}（{reason}）\n"]
        else:
            chunks = [f"## {path}（{len(body.splitlines())} 行）\n"] + body.splitlines(keepends=True)
            if not chunks[-1].endswith("\n"):
                chunks[-1] += "\n"
        for chunk in chunks:
            while width(chunk) > limit:
                if current:
                    parts.append(current)
                    current = ""
                cut = limit // 2  # 全文字が絵文字でも上限に収まる
                parts.append(chunk[:cut])
                chunk = chunk[cut:]
            if current and width(current) + width(chunk) > limit:
                parts.append(current)
                current = f"（{path} の続き）\n" if not chunk.startswith(("## /", "⚠️ 不足")) else ""
                if width(current) + width(chunk) > limit:
                    current = ""
            current += chunk
    return parts + ([current] if current else [])


def part(index, slots, mode, role=None):
    limit = int(os.environ.get("AIENV_MUST_READ_PART_CHARS") or PART_CHARS)
    rows = load_role(role) if role else load(mode)
    parts = split(rows, limit)
    if index > len(parts):
        return ""
    total = len(parts)
    head = f"【必読ノート {index}/{total}】{f'役＝{role}' if role else f'モード＝{mode}'}。全 {total} 個がそろって全文（届く順番は決まっていない）\n"
    if not role and mode not in MODE_NOTES:
        head += "⚠️ モードが読めないので共通の必読だけを渡した。どのモードで進めるかを本人に確かめる\n"
    missing = sum(body is None for _, body, _ in rows)
    if missing:
        head += f"⚠️ 必読が {missing} 件不足。読了として扱わず、{'自分で読めなければ報告に書く' if role else '最初の応答で本人に伝える'}\n"
    if total > slots:
        head += f"⚠️ 渡す枠が足りず {slots + 1} 個目から後ろは届かない。足りないノートは Read で全文を読む\n"
    return f"{head}\n{parts[index - 1]}\n（必読ノート {index}/{total} ここまで）"


def main():
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="command", required=True)
    one = commands.add_parser("part")
    one.add_argument("index", type=int)
    one.add_argument("slots", type=int)
    one.add_argument("--mode", default="unknown")
    one.add_argument("--role")
    paths = commands.add_parser("role-notes")
    paths.add_argument("--role", required=True)
    note = commands.add_parser("mode-note")
    note.add_argument("--mode", required=True, choices=MODE_NOTES)
    args = parser.parse_args()
    if args.command == "role-notes":
        print("\n".join(role_notes(args.role)))
        return
    if args.command == "mode-note":
        rows = read(mode_notes(args.mode))
        for note, body, reason in rows:
            if body is None:
                sys.exit(f"⚠️ 不足：{vault() / note}（{reason}）")
        print("\n".join(body for _, body, _ in rows))
        return
    text = part(args.index, args.slots, args.mode, args.role)
    if text:
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "SessionStart", "additionalContext": text}}, ensure_ascii=False))


if __name__ == "__main__":
    main()
