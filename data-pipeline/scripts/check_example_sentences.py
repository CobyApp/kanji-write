#!/usr/bin/env python3
"""Check hand-written example sentences (sources/curated/examples*.tsv).

One tab-separated line per word:

    surface  reading  sentence  ko  zh  en  distractors

The target word is bracketed exactly as it is inflected in the sentence
(`毎朝六時に[起き]ます。`), so linking it to the dictionary word is never a guess.
`distractors` is `-`, or three `form` / `form=dictionary form` entries joined by
`|` that turn the sentence into a 文脈規定 question.

    python scripts/check_example_sentences.py FILE [--need IN.tsv]

With `--kanji` it checks `kanji_examples_*.tsv` instead, for rare kanji that have
no dictionary word: `kanji  sentence  ko  zh  en`.
"""
from __future__ import annotations

import argparse
import re
import sqlite3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DB = ROOT.parent / "app/Sources/DictionaryClient/Resources/kanji.sqlite"
LEVELS = ["N5", "N4", "N3", "N2", "N1"]
HANGUL, KANA = re.compile(r"[가-힣]"), re.compile(r"[ぁ-ゖァ-ヺー]")
BRACKET = re.compile(r"\[([^\[\]]+)\]")
# Unambiguously traditional forms; the app's Chinese is Simplified.
TRADITIONAL = set("學國會發經對開關長書說話語車門見體點電東馬魚鳥麼還這個們時來為過實際讓應該"
                  "請問題歲氣買賣讀寫聽覺愛親樂樣歡錢鐵錯飯館員張單雙雖難離靜頭風飛養")


def is_kanji(ch: str) -> bool:
    return "㐀" <= ch <= "鿿" or ch in "々〆ヶ" or "豈" <= ch <= "﫿"


def parse(line: str) -> list[str]:
    return [c.strip() for c in line.rstrip("\n").split("\t")]


class Checker:
    def __init__(self, db: Path = DB) -> None:
        conn = sqlite3.connect(f"file:{db}?mode=ro", uri=True)
        self.words = {(s, r): lv for s, r, lv in conn.execute(
            "SELECT surface, reading_kana, jlpt_level FROM word")}
        self.surfaces = {s for s, _ in self.words}
        self.kanji_level = {k: lv for k, lv in conn.execute(
            "SELECT literal, jlpt_level FROM kanji")}
        conn.close()

    @staticmethod
    def translation_problems(ko: str, zh: str, en: str) -> list[str]:
        out: list[str] = []
        if not HANGUL.search(ko) or KANA.search(ko) or re.search(r"[㐀-鿿]", ko):
            out.append("Korean translation missing or not pure Korean")
        if not re.search(r"[㐀-鿿]", zh) or KANA.search(zh) or HANGUL.search(zh):
            out.append("Chinese translation missing or mixed script")
        if TRADITIONAL & set(zh) - set("请"):
            out.append("traditional characters: " + "".join(TRADITIONAL & set(zh)))
        if not re.search(r"[A-Za-z]{2}", en) or re.search(r"[぀-鿿가-힣]", en):
            out.append("English translation missing or mixed script")
        return out

    def problems(self, row: list[str]) -> list[str]:
        if len(row) != 7:
            return [f"{len(row)} columns, want 7"]
        surface, reading, marked, ko, zh, en, distractors = row
        out: list[str] = []
        if (surface, reading) not in self.words:
            return ["word is not in the dictionary"]
        found = BRACKET.findall(marked)
        if len(found) != 1:
            return [f"{len(found)} bracketed words, want 1"]
        form = found[0]
        text = marked.replace("[", "").replace("]", "")
        # The kanji of the word must survive inflection.
        if [c for c in surface if is_kanji(c)] != [c for c in form if is_kanji(c)]:
            out.append(f"[{form}] does not keep the kanji of {surface}")
        stem = re.match(r".*[㐀-鿿々〆ヶ]", surface)
        if stem and not form.startswith(stem.group(0)):
            out.append(f"[{form}] does not start like {surface}")
        at = marked.index("[")
        before = marked[at - 1] if at else ""
        after = marked[marked.index("]") + 1:][:1]
        if (before and is_kanji(before) and is_kanji(form[0])) or (
                after and is_kanji(after) and is_kanji(form[-1])):
            out.append("kanji touches the word (part of a compound?)")
        if not 8 <= len(text) <= 40:
            out.append(f"length {len(text)}, want 8-40")
        if not text.endswith(("。", "！", "？")) or sum(map(text.count, "。！？")) != 1:
            out.append("must be one sentence ending in 。！？")
        if re.search(r"[\sA-Za-z가-힣<>()（）]", text):
            out.append("space, markup or foreign script in the sentence")
        level = self.words[surface, reading]
        if level in ("N5", "N4", "N3"):
            limit = LEVELS.index(level) + 1
            hard = sorted({c for c in text.replace(form, "", 1)
                           if is_kanji(c) and c not in "々〆ヶ"
                           and LEVELS.index(self.kanji_level.get(c) or "N1") > limit})
            if hard:
                out.append("kanji too hard for the level (write in kana): " + "".join(hard))
        out += self.translation_problems(ko, zh, en)
        if distractors != "-":
            options = [d.partition("=") for d in distractors.split("|")]
            forms = [o[0].strip() for o in options]
            if len(forms) != 3 or len({*forms, form}) != 4:
                out.append("want 3 distinct distractors different from the answer")
            for shown, _, base in options:
                if (base or shown).strip() not in self.surfaces:
                    out.append(f"distractor {(base or shown).strip()} is not a dictionary word")
        return out

    def kanji_problems(self, row: list[str]) -> list[str]:
        if len(row) != 5:
            return [f"{len(row)} columns, want 5"]
        literal, text, ko, zh, en = row
        out = [] if literal in self.kanji_level else ["unknown kanji"]
        if literal not in text:
            out.append("sentence does not show the kanji")
        if not 6 <= len(text) <= 45 or not text.endswith(("。", "！", "？")):
            out.append("want one sentence of 6-45 characters ending in 。！？")
        if re.search(r"[\s<>\[\]（）()가-힣]", text):
            out.append("space, markup or foreign script in the sentence")
        return out + self.translation_problems(ko, zh, en)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("file")
    parser.add_argument("--need", help="tsv of id, level, surface, reading… that must be covered")
    parser.add_argument("--kanji", action="store_true")
    args = parser.parse_args()
    key, text_at = (1, 1) if args.kanji else (2, 2)
    checker, bad, seen, texts = Checker(), 0, set(), set()
    for n, line in enumerate(open(args.file, encoding="utf-8"), 1):
        if not line.strip() or line.startswith("#"):
            continue
        row = parse(line)
        problems = checker.kanji_problems(row) if args.kanji else checker.problems(row)
        if tuple(row[:key]) in seen:
            problems.append("duplicate entry")
        if len(row) > text_at and row[text_at] in texts:
            problems.append("duplicate sentence")
        seen.add(tuple(row[:key]))
        texts.add(row[text_at] if len(row) > text_at else "")
        if problems:
            bad += 1
            print(f"{n}: {row[0]}: " + "; ".join(problems))
    if args.need:
        need = [tuple(l.split("\t")[:1] if args.kanji else l.split("\t")[2:4]) for l in open(args.need, encoding="utf-8") if l.strip()]
        missing = [w for w in need if w not in seen]
        print(f"missing {len(missing)}: {missing[:15]}")
        bad += len(missing)
    print(f"{len(seen)} entries, {bad} problems")
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
