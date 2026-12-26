#!/usr/bin/env bash
# S1: 共通書式・単語での照合・設定と直接編集の不変条件。
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/recall-s1.XXXXXX")"
export HOME="$TEST_ROOT/home"
export PYTHONDONTWRITEBYTECODE=1
unset VAULT_RECALL_CONFIG VAULT_RECALL_MAX_ITEMS VAULT_RECALL_TEXT_CHARS VAULT_RECALL_KEYWORD_BUDGET_MS
mkdir -p "$HOME"

trap 'rm -rf "$TEST_ROOT"' EXIT
python3 - "$REPO_ROOT/ai-brain/executor" <<'PY'
import json
import os
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, sys.argv[1])
import keyword_recall_helper as recall
from vault_lib import read_recall_records

LESSON_SCENE = "安全柵のテストを減らす"
LESSON_PROMPT = "安全柵のテストを減らしたい"
DECISION_SCENE = "直すのは別のタスクに回す"
DECISION_PROMPT = "設定は写しから戻して、直すのは別のタスクに回そう"


def lesson(identifier="safety-tests", text="安全柵が守る振る舞いを確認する。", scene=LESSON_SCENE, words="安全柵・ガード・減ら"):
    return f"""## 教訓: {identifier}
- 教訓1行: {text}
- 単語: {words}
- 効く場面:
  - {scene}
- 起きたこと: 安全柵まで削る案になった。
- 発生記録:
  - 2026-11-01 [[Fragments/2026-11/2026-11-01#初回]] [[Knowledge/検証]]
  - 2026-11-02 [[Fragments/2026-11/2026-11-02#再発]]
"""


def decision(scene=DECISION_SCENE, words="写し・別のタスク・後回し"):
    return f"""# 応急処置で終わらせない
- 判断1行: 応急処置で終わらせない
- 単語: {words}
- 効く場面:
  - {scene}
- 判断の日付: 2026-11-01

## 理由
旧案を撤回した経緯を説明する本文。本文全体は注入しない。
"""


class RecallTest(unittest.TestCase):
    def setUp(self):
        self.vault = Path.home() / self._testMethodName
        self.vault.mkdir()

    def note(self, source, text):
        path = self.vault / source
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def run_recall(self, prompt, **overrides):
        return recall.recall_records(self.vault, prompt, recall.load_recall_config(**overrides))

    def test_shared_records_and_exclusions(self):
        self.note("Knowledge/traps.md", "# 罠集\n" + lesson()
                  + "- 状態: 規則化見送り（2026-11-02）\n"
                  + "## 補足\n- 教訓1行: 別の節は取り込まない\n"
                  + lesson("second") + "- 状態: 規則化済み → [[Preferences/安全#確認]]\n"
                  + lesson("missing").replace("- 効く場面:\n  - " + LESSON_SCENE + "\n", "")
                  + "```markdown\n" + lesson("example") + "```\n")
        # 現役ノートの本文にある退役への言及は、日付・警告付きでも失効バナーではない。
        self.note("Decisions/current.md",
                  "> ⚠️ 2026-09-17 B-1 により、installer の effort 生成は AC-1 通過後に退役。白紙化バナーではない。\n"
                  + decision())
        self.note("Knowledge/retired.md", "---\nretired: true\n---\n" + lesson())
        self.note("Decisions/withdrawn.md", "> ⚠️撤回済み（2026-10-31）：本文は当時の記録。\n" + decision())
        self.note("Decisions/blank.md", "# 履歴\n> ⚠️ **白紙化済み（2026-07-20）**: 履歴として保全。\n" + decision())
        # Knowledge/streaming-ai-work.md:27 の現物表記。
        self.note("Knowledge/streaming-ai-work.md",
                  "> ⚠️ **撤回済み企画の資料（2026-08-05 バナー付与）**: 本ノートの実行計画は現役でない。\n"
                  + lesson())
        self.note("Decisions/README.md", decision())
        self.note("Decisions/example.md", "# 判断の書式例\n~~~markdown\n" + decision() + "~~~\n")
        self.note("Preferences/rule.md", decision())
        records, issues = read_recall_records(self.vault)
        self.assertEqual([r["id"] for r in records],
                         ["Knowledge/traps.md#safety-tests", "Knowledge/traps.md#second", "Decisions/current.md"])
        first, second, current = records
        self.assertEqual(set(first), {"kind", "id", "source", "text", "situations", "words", "occurrences", "state"})
        self.assertEqual(first["situations"], [LESSON_SCENE])
        self.assertEqual(first["state"], "規則化見送り（2026-11-02）")
        self.assertTrue(second["state"].startswith("規則化済み"))
        self.assertEqual(len(first["occurrences"]), 2)  # 複数出典でも1行は1発生。
        self.assertEqual(first["occurrences"][0], {
            "date": "2026-11-01", "source": "[[Fragments/2026-11/2026-11-01#初回]] [[Knowledge/検証]]"})
        self.assertEqual(set(current), {"kind", "id", "source", "text", "situations", "words", "date"})
        self.assertEqual(current["date"], "2026-11-01")
        self.assertIn({"id": "Knowledge/traps.md#missing", "source": "Knowledge/traps.md", "fields": ["効く場面"]}, issues)
        # 日付・経緯の欠けも、text/場面があるレコードとは別に報告する。
        self.note("Knowledge/incomplete.md", lesson().replace("- 起きたこと: 安全柵まで削る案になった。\n", ""))
        self.assertIn("起きたこと", read_recall_records(self.vault)[1][0]["fields"])

    def test_words_match_and_render(self):
        self.note("Knowledge/lesson.md", lesson())
        self.note("Decisions/2026-11-01-no-stopgap-only.md", decision())
        self.note("Decisions/old.md", decision(words="なし"))
        self.note("Decisions/withdrawn.md", "> ⚠️ **撤回済み（2026-10-31）**: 履歴\n" + decision(words="撤回専用"))
        result = self.run_recall(LESSON_PROMPT)
        self.assertEqual(result["text"].splitlines(), [
            recall.GUIDE, "- 安全柵が守る振る舞いを確認する。（安全柵・減ら）— Knowledge/lesson.md#safety-tests"])
        # 言い方が違っても、近い言葉を付けてあれば見つかる。
        self.assertIn("lesson.md", self.run_recall("ガードはいらない")["text"])
        self.assertIn("no-stopgap-only", self.run_recall(DECISION_PROMPT)["text"])
        # 単語の無い発言・「なし」・撤回済みは出さない。場面や本文の言葉だけでは出さない。
        for prompt in ("合ってます", "なし", "撤回専用", "振る舞いを確認する"):
            self.assertEqual(self.run_recall(prompt)["text"], "", prompt)
        self.assertNotIn("old.md", self.run_recall(DECISION_PROMPT)["text"])
        # 全角・大小文字の違いは同じとみなし、重なる語は長い方だけを数える。
        self.assertEqual(recall.matched_words(["push", "公開", "非公開"], recall.normalize("非公開へＰＵＳＨ")),
                         ["push", "非公開"])

    def test_tools_have_their_own_place(self):
        header = "# 一覧\n| 発見日 | 名前 | 状態 | 導入 | 想起語 | 根拠 |\n| --- | --- | --- | --- | --- | --- |\n"
        row = "| 2026-07-0{0} | [道具{0}](https://example.com/{0}) | {1} | 未 | {2} | 記録 |\n"
        self.note("Projects/adoption-candidates.md", header + row.format(1, "候補（まだ）", "ドット絵・ズレ")
                  + row.format(2, "**見送り**（理由）", "ドット絵") + row.format(3, "採用", "音声"))
        # 記録が上限まで埋まっていても、道具は別の枠で出る。
        self.note("Knowledge/lesson.md", lesson("x", words="ドット絵") + lesson("y", words="ドット絵"))
        result = self.run_recall("ドット絵のズレを直したい", max_items=1)
        self.assertEqual(result["text"].splitlines()[-3:], [
            recall.TOOL_GUIDE, "- 道具1＝候補（ドット絵・ズレ）— Projects/adoption-candidates.md",
            "- 道具2＝見送り（ドット絵）— Projects/adoption-candidates.md"])
        self.assertEqual(len(result["candidates"]), 3)
        with patch.dict(os.environ, {"VAULT_RECALL_MAX_TOOLS": "1"}):
            self.assertNotIn("道具2", self.run_recall("ドット絵のズレ")["text"])
        self.assertEqual(self.run_recall("関係のない話")["text"], "")

    def test_order_limits_budget_and_next_read(self):
        path = self.note("Knowledge/lesson.md", lesson("x") + lesson("y", words="安全柵"))
        self.note("Decisions/decision.md", decision(words="安全柵・テスト・減ら"))
        result = self.run_recall(LESSON_PROMPT)
        self.assertEqual([r["id"] for r in result["candidates"]],
                         ["Decisions/decision.md", "Knowledge/lesson.md#x", "Knowledge/lesson.md#y"])
        config = recall.load_recall_config()
        config["max_items"] = 1
        config_path = Path.home() / "recall.json"
        config_path.write_text(json.dumps(config), encoding="utf-8")
        with patch.dict(os.environ, {"VAULT_RECALL_CONFIG": str(config_path)}):
            self.assertEqual(len(self.run_recall(LESSON_PROMPT)["candidates"]), 1)
        with patch.dict(os.environ, {"VAULT_RECALL_TEXT_CHARS": "3"}):
            self.assertIn("- 安全柵…", self.run_recall(LESSON_PROMPT)["text"])
        read_text = Path.read_text

        def read_past_deadline(note, *args, **kwargs):
            text = read_text(note, *args, **kwargs)
            if note == path:
                self.assertEqual(clock.return_value, 10.0)  # 読取開始時は期限内。
                clock.return_value = 10.002  # 本文を読む間に1msの予算を超える。
            return text

        with patch.dict(os.environ, {"VAULT_RECALL_KEYWORD_BUDGET_MS": "1"}), \
                patch.object(recall.time, "monotonic", return_value=10.0) as clock, \
                patch.object(Path, "read_text", read_past_deadline):
            with self.assertRaises(recall.BudgetExceeded):
                self.run_recall(LESSON_PROMPT)
            self.assertEqual(clock.return_value, 10.002)  # 開始前に打ち切られていない。
        path.write_text(path.read_text(encoding="utf-8").replace("安全柵が守る振る舞いを確認する。", "安全柵を確認してから減らす。"), encoding="utf-8")
        next_result = self.run_recall(LESSON_PROMPT)
        self.assertIn("- 安全柵を確認してから減らす。", next_result["text"])
        self.assertEqual(next_result["candidates"][1]["id"], result["candidates"][1]["id"])


unittest.main(argv=[sys.argv[0]], verbosity=2)
PY
