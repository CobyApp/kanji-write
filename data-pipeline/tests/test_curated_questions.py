"""The curated expansion of the thin exam sections."""
import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
QUESTIONS = [json.loads(line) for line in
             (ROOT / "sources/kanken_curated_questions.jsonl").read_text("utf-8").splitlines()]


def test_every_question_is_well_formed():
    for q in QUESTIONS:
        assert len(set(q["options"])) == len(q["options"]) == (5 if q["kind"] == "kousei" else 4)
        assert 0 <= q["answer"] < len(q["options"])
        assert set(q["explanations"]) == {"ko", "ja", "zh", "en"}
        assert all(q["explanations"].values())
        assert not any(re.search("[가-힣]", q["explanations"][k]) for k in ("ja", "zh", "en"))
        assert q["focus"] is None or q["focus"] in q["prompt"]


def test_prompts_are_unique_and_new():
    keys = Counter((q["kind"], q["prompt"]) for q in QUESTIONS)
    assert max(keys.values()) == 1
    for path in (ROOT / "sources").glob("*_questions.jsonl"):
        if path.name != "kanken_curated_questions.jsonl":
            for line in path.read_text("utf-8").splitlines():
                if line.strip():
                    q = json.loads(line)
                    assert (q["kind"], q["prompt"]) not in keys


def test_goji_shows_the_slip_and_not_the_answer():
    for q in (q for q in QUESTIONS if q["kind"] == "goji"):
        sentence, ask = q["prompt"].split("。傍線部") if "。傍線部" in q["prompt"] else (q["prompt"], "")
        assert q["options"][q["answer"]] not in sentence
        slip = re.search("<u>(.+?)</u>", sentence).group(1)
        assert slip not in q["options"]


def test_answers_are_spread_over_the_options():
    spread = Counter(q["answer"] for q in QUESTIONS if q["kind"] != "kousei")
    assert min(spread.values()) > 0.8 * sum(spread.values()) / 4
