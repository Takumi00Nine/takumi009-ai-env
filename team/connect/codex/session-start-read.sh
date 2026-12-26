#!/usr/bin/env bash
# 開始時（SessionStart・SubagentStart）に、役に応じた必読ノートの全文を渡す。
#   マックリーダー＝共通の必読5ファイルと今のモードのノート／プロジェクトリーダー＝親の必読／ワーカー＝共通2つと自分の職種
# プロジェクトリーダーとワーカーは、会話を再開しただけなら渡さない（本文が会話に残っている）。
# ワーカーの職種＝codex-exec.sh が渡す AIENV_CODEX_WORKER_ROLE。会話の中で作るワーカーは入力の agent_type。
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


def load_reader():
    sys.dont_write_bytecode = True
    spec = importlib.util.spec_from_file_location("notes_reader", lookup("ai-brain.must-read"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def render(reader, rows):
    return "\n\n".join(f"⚠️ 不足：{reader.vault() / note}（{reason}）" if body is None
                       else f"## {reader.vault() / note}（{len(body.splitlines())} 行）\n{body}"
                       for note, body, reason in rows)


def role_context(role):
    reader = load_reader()
    rows = reader.load_role(role)
    missing = sum(body is None for _, body, _ in rows)
    opening = (f"必読{len(rows)}ノートのうち {missing} 件が不足。読了として扱わず、自分で読めなければ報告に書く"
               if missing else f"必読{len(rows)}ノート＝全文注入済み（{len(rows)}/{len(rows)}）")
    return f"{opening}\n役＝{role}\n\n{render(reader, rows)}"


try:
    data = json.loads(os.environ["AIENV_HOOK_INPUT"])
except ValueError:
    data = {}
if not isinstance(data, dict):
    data = {}
event = "SubagentStart" if data.get("hook_event_name") == "SubagentStart" else "SessionStart"
worker = os.environ.get("AIENV_CODEX_WORKER") == "1"
kept = data.get("source") in ("resume", "fork")

context = ""
if event == "SubagentStart" or worker:
    role = str(data.get("agent_type") if event == "SubagentStart" else os.environ.get("AIENV_CODEX_WORKER_ROLE") or "")
    # 職種の定義が無い種類（汎用など）には渡さない。
    known = {path.stem for path in (LEDGER.parents[2] / "team/rules/agents").glob("*.md")}
    if role in known and not kept:
        context = role_context(role)
elif os.environ.get("AIENV_CODEX_PROJECT_LEADER") == "1":
    if not kept:
        context = role_context("project_leader")
else:
    # 想起で出した記録を消す（要約の後は、前に出した一覧が会話から落ちるため）。
    try:
        subprocess.run(["bash", lookup("ai-brain.recall"), "--leader", "codex", "--forget-shown"],
                       input=os.environ["AIENV_HOOK_INPUT"], capture_output=True, text=True)
    except (OSError, subprocess.CalledProcessError):
        pass
    reader = load_reader()
    session = data.get("session_id") or ""
    switcher = lookup("team.session-mode")
    mode = subprocess.run([sys.executable, switcher, "current", "--session", session],
                          capture_output=True, text=True).stdout.strip() or "unknown"
    rows = reader.load(mode)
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
    context = opening + "\n\n" + render(reader, rows)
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
    "hookEventName": event, "additionalContext": context,
}}, ensure_ascii=False))
PY
