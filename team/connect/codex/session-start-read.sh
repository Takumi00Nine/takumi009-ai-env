#!/usr/bin/env bash
# リーダーの SessionStart に、共通の必読5ファイルと今のモードのノートの全文を渡す。ワーカーは対象外。
# 本体・Python の起動失敗は hooks.json の登録コマンドが不足JSONに変換する。
AIENV_HOOK_INPUT="$(cat 2>/dev/null)" AIENV_CODEX_CONNECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" python3 - <<'PY'
import importlib.util
import json
import os
import subprocess
import sys
from pathlib import Path

LEDGER = Path(os.environ["AIENV_CODEX_CONNECT_DIR"]).parents[2] / "core/assembly/ledger-tool.sh"


def lookup(key):
    return subprocess.run([str(LEDGER), "lookup", key],
                          capture_output=True, text=True, check=True).stdout.splitlines()[0]


context = ""
if os.environ.get("AIENV_CODEX_WORKER") != "1" and os.environ.get("AIENV_CODEX_PROJECT_LEADER") == "1":
    context = "親の必読は起動依頼の10文書参照に従い、全文を読む。正本は mode-team「親の仕事」。"
elif os.environ.get("AIENV_CODEX_WORKER") != "1":
    sys.dont_write_bytecode = True
    spec = importlib.util.spec_from_file_location("notes_reader", lookup("ai-brain.must-read"))
    reader = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(reader)
    try:
        session = json.loads(os.environ["AIENV_HOOK_INPUT"]).get("session_id") or ""
    except (ValueError, AttributeError):
        session = ""
    switcher = lookup("team.session-mode")
    mode = subprocess.run([sys.executable, switcher, "current", "--session", session],
                          capture_output=True, text=True).stdout.strip() or "unknown"
    rows = reader.load(mode)
    sections = [f"⚠️ 不足：{reader.vault() / note}（{reason}）" if body is None
                else f"## {reader.vault() / note}（{len(body.splitlines())} 行）\n{body}"
                for note, body, reason in rows]
    missing = sum(body is None for _, body, _ in rows)
    opening = (
        f"必読{len(rows)}ファイルのうち {missing} 件が不足。読了として扱わず、最初の応答で本人に伝える"
        if missing else f"必読{len(rows)}ファイル＝全文注入済み（{len(rows)}/{len(rows)}）"
    )
    if mode == "unknown":
        opening += "\n⚠️ モードが読めないので共通の必読だけを渡した。どのモードで進めるかを本人に確かめる"
    else:
        opening += f"\n今のモード＝{mode}"
    opening += f"。本人がモードを変えたら、次の作業の前に実行する: python3 {switcher} switch <solo|lean|team>"
    context = opening + "\n\n" + "\n\n".join(sections)
    try:
        command = ["python3", lookup("ai-brain.health-judge"), "observe"]
        if os.environ.get("HEALTH_JUDGE_NOW"):
            command += ["--now", os.environ["HEALTH_JUDGE_NOW"]]
        result = subprocess.run(command, capture_output=True, text=True)
        if result.returncode == 0:
            health = json.loads(result.stdout)
            recall = ", ".join(f"{leader}={state}" for leader, state in health["sources"]["recall"].items())
            health_text = f"【外部脳ヘルス】stage={health['stage']} recall={recall}"
            for item in health["items"]:
                health_text += "\n- " + item.get("result", item.get("detail", ""))
        else:
            raise ValueError("共通観測の失敗")
    except Exception:
        health_text = "【外部脳ヘルス】判定不能（共通観測・保存に失敗）"
    context += "\n\n" + health_text

print(json.dumps({"hookSpecificOutput": {
    "hookEventName": "SessionStart", "additionalContext": context,
}}, ensure_ascii=False))
PY
