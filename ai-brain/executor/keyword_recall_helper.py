#!/usr/bin/env python3
"""教訓・判断を、付けておいた単語で探す。両リーダーの共通入口と棚卸しが使う設定を持つ。"""
import json
import math
import os
import pathlib
import time
import unicodedata

from vault_lib import read_recall_records, read_tool_list

RECALL_CONFIG_PATH = pathlib.Path(__file__).resolve().parent.parent / "data" / "recall.json"

class BudgetExceeded(Exception):
    """場面照合の時間予算を使い切ったことを示す。"""


def load_recall_config(path=None, **overrides):
    """入口で一度だけ解決する。既定値は data/recall.json のみ。

    VAULT_RECALL_CONFIG でファイルを変更できる。各値は
    VAULT_RECALL_MAX_ITEMS / VAULT_RECALL_MAX_TOOLS / VAULT_RECALL_TEXT_CHARS /
    VAULT_RECALL_KEYWORD_BUDGET_MS、最後に呼出元の引数で上書きする。
    """
    config_path = path or os.environ.get("VAULT_RECALL_CONFIG") or RECALL_CONFIG_PATH
    config = json.loads(pathlib.Path(RECALL_CONFIG_PATH).read_text(encoding="utf-8"))
    if pathlib.Path(config_path) != pathlib.Path(RECALL_CONFIG_PATH):
        config.update(json.loads(pathlib.Path(config_path).read_text(encoding="utf-8")))
    env_names = {"max_items": "VAULT_RECALL_MAX_ITEMS",
                 "max_tools": "VAULT_RECALL_MAX_TOOLS",
                 "text_chars": "VAULT_RECALL_TEXT_CHARS",
                 "budget_ms": "VAULT_RECALL_KEYWORD_BUDGET_MS"}
    for key, env_name in (("log_path", "VAULT_RECALL_LOG"),
                          ("shown_dir", "VAULT_RECALL_SHOWN_DIR"),
                          ("health_path", "HEALTH_RECALL_OBSERVATION_FILE")):
        if env_name in os.environ:
            config[key] = os.environ[env_name]
        if key in config:
            config[key] = os.path.expanduser(config[key])
    for key, env_name in env_names.items():
        if env_name in os.environ:
            config[key] = os.environ[env_name]
    config.update({key: value for key, value in overrides.items() if value is not None})
    for key in env_names:
        config[key] = float(config[key])
        if not math.isfinite(config[key]):
            raise ValueError(f"{key} は有限の数値が必要です")
    for key in ("max_items", "max_tools", "text_chars"):
        if config[key] < 0 or not config[key].is_integer():
            raise ValueError(f"{key} は0以上の整数が必要です")
        config[key] = int(config[key])
    if config["budget_ms"] < 0:
        raise ValueError("budget_ms は0以上が必要です")
    return config


GUIDE = ("【過去の記録】発言の単語で見つかったもの（当たった数の多い順）。読むかは話の中身で決める＝"
         "やることがはっきりした指示だけなら読まない。相談・議論・指摘・決まりや仕組みを変える話なら、"
         "関係しそうなものを読んでから答える")
TOOL_GUIDE = ("【気になる道具の一覧】発言の単語で見つかったもの。今の作業に本当に合うものだけ、本人に"
              "「一覧の○○が使えそうです。理由は…」と1行で伝える（同じ会話で同じものは1度だけ・迷ったら出さない）。"
              "見送りは勧めず、前に見送った理由を知るために使う")


def normalize(text):
    text = unicodedata.normalize("NFKC", text).lower()
    return "".join(ch for ch in text
                   if not ch.isspace() and not unicodedata.category(ch).startswith("P"))


def matched_words(words, prompt):
    """発言に含まれる単語。「公開」と「非公開」のように重なる語は長い方だけを数える。"""
    found = {word for word in words if normalize(word) and normalize(word) in prompt}
    return [word for word in words if word in found
            and not any(word != other and normalize(word) in normalize(other) for other in found)]


def format_recall_records(records, text_chars):
    if not records:
        return ""
    lines = [GUIDE]
    for record in records:
        text = record["text"]
        text = text if len(text) <= text_chars else text[:text_chars] + "…"
        lines.append(f"- {text}（{'・'.join(record['matched'])}）— {record['id']}")
    return "\n".join(lines)


def format_tools(tools):
    if not tools:
        return ""
    return "\n".join([TOOL_GUIDE] + [f"- {tool['name']}＝{tool['status']}（{'・'.join(tool['matched'])}）— {tool['source']}"
                                     for tool in tools])


def recall_records(vault_root, prompt, config, started_at=None, shown=frozenset()):
    """共通入口から使う S1 の読取→照合→順位→整形。Vault には書かない。

    config は load_recall_config で解決済みのものを渡す。入口で計測した
    started_at も渡せる。期限を超えたら途中結果を返さず BudgetExceeded。
    shown＝この会話で出した id。件数を絞った後に外し、空いた分を下の順位で埋めない。
    戻り値は {candidates: 共通レコード＋matched, text: 文面, issues: 書式不備}。
    """
    started_at = time.monotonic() if started_at is None else started_at
    deadline = started_at + config["budget_ms"] / 1000
    if time.monotonic() >= deadline:
        raise BudgetExceeded()
    records, issues = read_recall_records(vault_root)
    prompt = normalize(prompt)
    candidates = []
    for record in records:
        if time.monotonic() >= deadline:
            raise BudgetExceeded()
        matched = matched_words(record["words"], prompt)
        if matched:
            candidates.append({**record, "matched": matched})
    # 同じ数なら新しいものから。教訓は最後に起きた日で並べる。
    candidates.sort(key=lambda record: record["id"])
    candidates.sort(key=lambda record: (len(record["matched"]), record.get("date") or max(
        (row["date"] for row in record.get("occurrences", [])), default="")), reverse=True)
    candidates = [record for record in candidates[:config["max_items"]] if record["id"] not in shown]
    # 道具は別の枠で出す（記録が多い話題でも埋もれさせない）。
    tools = [{**tool, "matched": matched} for tool in read_tool_list(vault_root)
             if (matched := matched_words(tool["words"], prompt))]
    tools.sort(key=lambda tool: len(tool["matched"]), reverse=True)
    tools = [tool for tool in tools[:config["max_tools"]] if tool["id"] not in shown]
    text = "\n".join(filter(None, (format_recall_records(candidates, config["text_chars"]), format_tools(tools))))
    if time.monotonic() >= deadline:
        raise BudgetExceeded()
    return {"candidates": candidates + tools, "text": text, "issues": issues}
