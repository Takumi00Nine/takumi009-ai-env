#!/usr/bin/env python3
"""会話ごとの今のモード（単独 solo／軽量 lean／チーム team）を記録し、読む。

使い方:
  session_mode.py switch <solo|lean|team> [--session ID]  この会話のモードを記録し、切り替え先の決まりの全文を出す
  session_mode.py current [--session ID]   今のモードを 1 語で出す（記録 → 配役表の値 → unknown）
  session_mode.py recorded [--session ID]  この会話で切り替えた記録だけを出す（無ければ空）
会話の番号は --session、無ければ実行中のツールの環境変数から取る。
記録は会話の番号ごとのファイル＝次の会話へは持ち越さない。
環境変数: AIENV_SESSION_MODE_DIR（記録の置き場）・AIENV_LOCAL_PROFILE_PATH（配役表）・BOOTSTRAP_ENABLE_LOCAL_PROFILE（0＝配役表を読まない）
経緯＝[[Decisions/2026-12-26-mode-notes-and-boot-injection]]
"""
import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

MODES = ("solo", "lean", "team")
REPO = Path(__file__).resolve().parents[2]
# Codex を先に見る＝Claude から起動した Codex には両方が渡るため。
SESSION_ENVS = ("CODEX_THREAD_ID", "CLAUDE_CODE_SESSION_ID")


def record_path(session):
    base = os.environ.get("AIENV_SESSION_MODE_DIR") or Path.home() / ".claude/logs/session-mode"
    return Path(base) / session


def recorded(session):
    if not session:
        return ""
    try:
        mode = record_path(session).read_text(encoding="utf-8").strip()
    except (OSError, UnicodeError):
        return ""
    return mode if mode in MODES else ""


def profile_mode():
    """配役表の team_mode。判定は解決器に任せ、開幕の表示（profile-status.sh）と同じ条件で読む。"""
    if os.environ.get("BOOTSTRAP_ENABLE_LOCAL_PROFILE") == "0":
        return "unknown"
    path = Path(os.environ.get("AIENV_LOCAL_PROFILE_PATH")
                or Path.home() / ".config/takumi009-ai-env/profile.md")
    if path.is_symlink() or not path.is_file():
        return "unknown"
    result = subprocess.run(
        [sys.executable, str(REPO / "team/executor/profile_resolve.py"), "resolve", str(path),
         "--agents-dir", str(REPO / "team/rules/agents")], capture_output=True, text=True)
    found = re.search(r"\tTEAM_MODE:(solo|lean|team)(\t|$)", result.stdout.strip("\n"))
    if result.returncode or not result.stdout.startswith("OK\t") or "UNKNOWN_EXTRA:" in result.stdout or not found:
        return "unknown"
    return found.group(1)


def switch(session, mode):
    if not session:
        sys.exit("会話の番号が分からないので記録できません。--session で渡してください")
    lookup = subprocess.run(["bash", str(REPO / "core/assembly/ledger-tool.sh"), "lookup", "ai-brain.must-read"],
                            capture_output=True, text=True)
    if lookup.returncode:
        sys.exit("必読ノートを読む部品が見つかりません。モードは変えていません")
    note = subprocess.run([sys.executable, lookup.stdout.splitlines()[0], "mode-note", "--mode", mode],
                          capture_output=True, text=True)
    if note.returncode:
        sys.exit(f"{note.stderr.strip()}\nモードは変えていません")
    path = record_path(session)
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(f"{path.name}.{os.getpid()}.tmp")
    temporary.write_text(mode + "\n", encoding="utf-8")
    temporary.replace(path)
    print(f"この会話のモードを {mode} に変えた。前のモードの決まりは使わず、ここから下の決まりに従う。\n\n{note.stdout}")


def main():
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="command", required=True)
    for name in ("switch", "current", "recorded"):
        command = commands.add_parser(name)
        if name == "switch":
            command.add_argument("mode", choices=MODES)
        command.add_argument("--session")
    args = parser.parse_args()
    session = args.session
    if session is None:
        session = next((os.environ[name] for name in SESSION_ENVS if os.environ.get(name)), "")
    if session and not re.fullmatch(r"[A-Za-z0-9_-]+", session):
        session = ""
    if args.command == "switch":
        switch(session, args.mode)
    elif args.command == "recorded":
        print(recorded(session))
    else:
        print(recorded(session) or profile_mode())


if __name__ == "__main__":
    main()
