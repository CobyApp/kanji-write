#!/usr/bin/env python3
"""Build the curated expansion of the thin exam sections.

Sources are the compact, hand-written tables in ``sources/curated/*.txt`` (one
question a line) plus, for 誤字訂正, the vetted 同音・同訓異字 bank: those
questions already pair a sentence with kanji that share a sound but are wrong
there, which is exactly the slip 誤字訂正 asks the candidate to spot.

Word meanings in the explanations come from the shipped database, so all four
languages stay consistent with the dictionary. Anything that cannot be built
safely (no kanji of the level, no meaning) is reported, never guessed.

    python scripts/build_curated_questions.py [--db PATH]
"""
from __future__ import annotations

import argparse
import json
import random
import re
import sqlite3
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from kanjipipe.ingest.example_sentences import parse_example_tables  # noqa: E402

CURATED = ROOT / "sources/curated"
OUT = ROOT / "sources/kanken_curated_questions.jsonl"
DEFAULT_DB = ROOT.parent / "app/Sources/DictionaryClient/Resources/kanji.sqlite"
SEED = 20261222
GOJI_PER_LEVEL = 120
LANGS = ("ko", "ja", "zh", "en")
KANJI = re.compile(r"[\u3400-\u9fff\U00020000-\U0002ffff]")
MARK = re.compile(r"\[(.+?)\]")

KOUSEI = {
    "ア": ("ア 同じような意味の漢字を重ねたもの", {
        "ko": "비슷한 뜻의 한자를 겹친 구성입니다", "ja": "似た意味の漢字を重ねた構成です",
        "zh": "由意思相近的汉字重叠而成", "en": "the two kanji have similar meanings"}),
    "イ": ("イ 反対または対応の意味を表す字を重ねたもの", {
        "ko": "반대되는 뜻의 한자를 겹친 구성입니다", "ja": "反対の意味の漢字を重ねた構成です",
        "zh": "由意思相反的汉字组成", "en": "the two kanji have opposite meanings"}),
    "ウ": ("ウ 前の字が後の字を修飾しているもの", {
        "ko": "앞 글자가 뒤 글자를 꾸미는 구성입니다", "ja": "前の字が後の字を修飾する構成です",
        "zh": "前字修饰后字", "en": "the first kanji modifies the second"}),
    "エ": ("エ 後の字が前の字の目的語・補語になっているもの", {
        "ko": "뒤 글자가 앞 글자의 목적어·보어인 구성입니다",
        "ja": "後の字が前の字の目的語・補語になる構成です",
        "zh": "后字是前字的宾语或补语", "en": "the second kanji is the object or complement of the first"}),
    "オ": ("オ 前の字が後の字の意味を打ち消しているもの", {
        "ko": "앞 글자가 뒤 글자의 뜻을 부정하는 구성입니다", "ja": "前の字が後の字の意味を打ち消す構成です",
        "zh": "前字否定后字的意思", "en": "the first kanji negates the second"}),
}
GOJI_ASK = "傍線部には誤って使われている漢字が一字ある。正しい漢字はどれか。"


class Builder:
    def __init__(self, db: Path) -> None:
        con = sqlite3.connect(f"file:{db}?mode=ro", uri=True)
        self.levels: dict[str, set[str]] = defaultdict(set)
        for literal, level in con.execute(
                "SELECT k.literal, m.level_label FROM kanji k "
                "JOIN kanken_membership m ON m.kanji_id = k.id"):
            self.levels[literal].add(level)
        for literal, level in con.execute(
                "SELECT literal, jlpt_level FROM kanji WHERE jlpt_level IS NOT NULL"):
            self.levels[literal].add(level)
        self.word_levels = {(s, r): lv for s, r, lv in con.execute(
            "SELECT surface, reading_kana, jlpt_level FROM word WHERE jlpt_level IS NOT NULL")}
        self.words: dict[str, dict[str, dict[str, str]]] = defaultdict(dict)
        for surface, reading, lang, text in con.execute(
                "SELECT w.surface, w.reading_kana, g.lang, g.text FROM word w "
                "JOIN word_gloss g ON g.word_id = w.id ORDER BY w.is_common DESC, g.id"):
            self.words[surface].setdefault(reading, {}).setdefault(lang, text)
        for line in (CURATED / "glosses.txt").read_text("utf-8").splitlines():
            if line.strip() and not line.startswith("#"):
                word, reading, ja, ko, zh, en = line.split("|")
                # Listed first, so it also wins when the word is looked up without a reading.
                known = self.words.get(word, {})
                self.words[word] = {reading: {"ja": ja, "ko": ko, "zh": zh, "en": en},
                                    **{r: m for r, m in known.items() if r != reading}}
        self.similar: dict[str, list[str]] = defaultdict(list)
        for a, b in con.execute(
                "SELECT a.literal, b.literal FROM kanji_similar s JOIN kanji a ON a.id = s.kanji_id "
                "JOIN kanji b ON b.id = s.similar_id ORDER BY s.kanji_id, s.rank"):
            self.similar[a].append(b)
        con.close()
        self.rng = random.Random(SEED)
        self.out: list[dict] = []
        self.skipped: list[str] = []
        self.seen: set[tuple[str, str]] = set()

    # -- helpers

    def literal(self, level: str, *texts: str) -> str | None:
        for text in texts:
            for char in text:
                if level in self.levels.get(char, ()):
                    return char
        return None

    def gloss(self, word: str, reading: str | None = None) -> tuple[str, dict[str, str]] | None:
        entries = self.words.get(word) or self.words.get(word.replace("剝", "剥"))
        if not entries:
            return None
        if reading is not None:
            if reading not in entries:
                return None
            found = reading
        else:
            found = next(iter(entries))
        meaning = entries[found]
        return (found, meaning) if all(meaning.get(k) for k in LANGS) else None

    def everyday_gloss(self, word: str) -> tuple[str, dict[str, str]] | None:
        """For a word given without its reading: the one a learner meets first,
        so 下手 is へた (JLPT N5), not したて."""
        taught = [r for r in self.words.get(word, ()) if (word, r) in self.word_levels]
        return self.gloss(word, max(taught, key=lambda r: self.word_levels[word, r])
                          if taught else None)

    def add(self, kind: str, level: str, literal: str | None, prompt: str, answer: str,
            wrong: list[str], explanations: dict[str, str], focus: str | None = None,
            options: list[str] | None = None) -> None:
        where = f"{level} {kind}: {prompt[:40]!r}"
        if literal is None:
            self.skipped.append(f"{where} — no {level} kanji")
            return
        if (kind, prompt) in self.seen:
            self.skipped.append(f"{where} — duplicate")
            return
        if options is None:
            options = [answer, *wrong]
            if len(options) != 4 or len(set(options)) != 4:
                self.skipped.append(f"{where} — options {options}")
                return
            self.rng.shuffle(options)
        self.seen.add((kind, prompt))
        self.out.append({
            "literal": literal, "level": level, "kind": kind, "prompt": prompt,
            "options": options, "answer": options.index(answer), "focus": focus,
            "explanations": explanations})

    def rows(self, name: str):
        level = ""
        for number, line in enumerate((CURATED / f"{name}.txt").read_text("utf-8").splitlines(), 1):
            if not line.strip() or line.startswith("#"):
                continue
            if line.startswith("@"):
                level = line[1:].strip()
                continue
            yield number, level, [cell.strip() for cell in line.split("|")]

    # -- hand-written sections

    def kousei(self) -> None:
        options = [label for label, _ in KOUSEI.values()]
        for _, level, (word, kind, parts) in self.rows("kousei"):
            label, why = KOUSEI[kind]
            found = self.gloss(word)
            if not found:
                self.skipped.append(f"{level} kousei {word} — no gloss")
                continue
            reading, meaning = found
            ex = {
                "ko": f"「{word}」({reading})은(는) '{meaning['ko']}'. 「{parts}」로 풀 수 있어, {why['ko']}.",
                "ja": f"「{word}」（{reading}）は「{parts}」と読み解ける。{why['ja']}。",
                "zh": f"「{word}」（{reading}）：{meaning['zh']}。可拆解为「{parts}」，{why['zh']}。",
                "en": f"{word} ({reading}) means \"{meaning['en']}\". Read as 「{parts}」, {why['en']}.",
            }
            self.add("kousei", level, self.literal(level, word),
                     f"次の熟語の構成を選びなさい。<u>{word}</u>", label, [], ex, word, options)

    def kotowaza(self) -> None:
        for _, level, (text, wrong, ja, ko, zh, en) in self.rows("kotowaza"):
            answer = MARK.search(text).group(1)
            full = MARK.sub(r"\1", text)
            ex = {"ko": f"「{full}」— {ko}", "ja": f"「{full}」。{ja}", "zh": f"「{full}」——{zh}",
                  "en": f"「{full}」— {en}"}
            self.add("kotowaza", level, self.literal(level, answer, full),
                     MARK.sub("<u>◯◯</u>", text), answer, wrong.split("、"), ex)

    def jukujikun(self) -> None:
        for _, level, (word, reading, wrong) in self.rows("jukujikun"):
            found = self.gloss(word, reading)
            m = found[1] if found else None
            def tail(lang: str, before: str) -> str:
                return f"{before}{m[lang]}" if m else ""
            ex = {
                "ko": f"「{word}」는 글자마다 읽지 않고 전체를 {reading}로 읽습니다.{tail('ko', ' 뜻: ')}",
                "ja": f"「{word}」は字ごとに読まず、全体で {reading} と読みます。{tail('ja', '意味：')}",
                "zh": f"「{word}」不逐字读，整体读作 {reading}。{tail('zh', '意思：')}",
                "en": f"{word} is read {reading} as a whole, not kanji by kanji.{tail('en', ' Meaning: ')}",
            }
            self.add("jukujikun", level, self.literal(level, word), f"<u>{word}</u>", reading,
                     wrong.split("、"), ex, word)

    def reading_in_context(self, name: str) -> None:
        for _, level, cells in self.rows(name):
            text, reading, wrong = cells[:3]
            word = MARK.search(text).group(1)
            if len(cells) == 7:
                m = dict(zip(("ja", "ko", "zh", "en"), cells[3:]))
            else:
                found = self.gloss(word, reading)
                if not found:
                    self.skipped.append(f"{level} {name} {word}({reading}) — no gloss")
                    continue
                m = found[1]
            ex = {
                "ko": f"「{word}」는 {reading}로 읽습니다. 뜻: {m['ko']}",
                "ja": f"「{word}」は {reading} と読みます。意味：{m['ja']}",
                "zh": f"「{word}」读作 {reading}。意思：{m['zh']}",
                "en": f"{word} is read {reading}. Meaning: {m['en']}",
            }
            underlined = MARK.sub(r"<u>\1</u>", text)
            head = "次の傍線部の読みをひらがなで答えよ。\n" if name == "hyogai" else ""
            self.add(name, level, self.literal(level, word, text), head + underlined, reading,
                     wrong.split("、"), ex, word)

    def goselect(self) -> None:
        for _, level, (meaning, answer, wrong) in self.rows("goselect"):
            words = [answer, *wrong.split("、")]
            found = {w: self.gloss(w) for w in words}
            if not found[answer]:
                self.skipped.append(f"{level} goselect {answer} — no gloss")
                continue
            ex = {}
            for lang in LANGS:
                parts = [f"{w}（{g[0]}）: {g[1][lang]}" for w, g in found.items() if g]
                ex[lang] = "\n".join(parts)
            self.add("goselect", level, self.literal(level, answer, *words),
                     f"次の意味にあてはまる語を選べ。\n<u>{meaning}</u>", answer, words[1:], ex)

    def goji_curated(self) -> None:
        for _, level, (text, right, wrong, word) in self.rows("goji"):
            bad = MARK.search(text).group(1)
            found = self.gloss(word)
            if not found:
                self.skipped.append(f"{level} goji {word} — no gloss")
                continue
            self.add_goji(level, self.literal(level, right, word), MARK.sub(r"<u>\1</u>", text),
                          bad, word, right, wrong.split("、"), found[0], found[1])

    def add_goji(self, level, literal, underlined, bad, word, right, wrong, reading, m,
                 sentence: dict[str, str] | None = None) -> None:
        s = sentence or {}
        def line(lang: str) -> str:
            return f"\n{s[lang]}" if s.get(lang) else ""
        ex = {
            "ko": f"'{bad}'이(가) 아니라 「{word}」({reading})가 바른 표기입니다. 뜻: {m['ko']}{line('ko')}",
            "ja": f"「{bad}」は誤りで、正しくは「{word}」（{reading}）。意味：{m['ja']}",
            "zh": f"「{bad}」有误，正确写法是「{word}」（{reading}）。意思：{m['zh']}{line('zh')}",
            "en": f"Not 「{bad}」 but 「{word}」 ({reading}): {m['en']}{line('en')}",
        }
        self.add("goji", level, literal, underlined + GOJI_ASK, right, wrong, ex)

    def gokeisei(self) -> None:
        for _, level, (text, answer, wrong, word, ja, ko, zh, en) in self.rows("gokeisei"):
            m = {"ja": ja, "ko": ko, "zh": zh, "en": en}
            ex = {"ko": f"「{word}」: {ko}", "ja": f"「{word}」＝{ja}。", "zh": f"「{word}」：{zh}",
                  "en": f"{word}: {m['en']}"}
            self.add("gokeisei", level, self.literal(level, answer, word, text), text, answer,
                     wrong.split("、"), ex)

    def iikae(self) -> None:
        for _, level, (text, answer, wrong, ja, ko, zh, en) in self.rows("iikae"):
            focus = MARK.search(text).group(1)
            self.add("iikae", level, self.literal(level, focus, text),
                     MARK.sub(r"<u>\1</u>", text), answer, wrong.split("、"),
                     {"ko": ko, "ja": ja, "zh": zh, "en": en}, focus)

    def youhou(self) -> None:
        for _, level, (word, good, bad, ja, ko, zh, en) in self.rows("youhou"):
            self.add("youhou", level, self.literal(level, word), word, good, bad.split("/"),
                     {"ko": ko, "ja": ja, "zh": zh, "en": en})

    def taigi(self) -> None:
        pairs: dict[str, list[tuple[str, str]]] = defaultdict(list)
        for _, level, (a, b) in self.rows("taigi"):
            pairs[level] += [(a, b), (b, a)]
        for level, items in pairs.items():
            kind = "hantai" if level in ("9級", "10級") else "taigi"
            for word, answer in items:
                pool = [w for w, _ in items if len(w) == len(answer) and w not in (word, answer)
                        # 最悪 must not be offered both 最良 and 最長.
                        and not (word[0] == "最" and w[0] == "最")]
                found = self.gloss(word), self.gloss(answer)
                if not all(found) or len(pool) < 3:
                    self.skipped.append(f"{level} {kind} {word}/{answer} — no gloss or distractors")
                    continue
                (yomi, m), (_, n) = found
                ex = {
                    "ja": f"「{word}（{yomi}）」の対義語は「{answer}」です。",
                    "ko": f"'{word}'({m['ko']})의 반대말은 '{answer}'({n['ko']})입니다.",
                    "zh": f"“{word}”（{m['zh']}）的反义词是“{answer}”（{n['zh']}）。",
                    "en": f"The opposite of {word} ({m['en']}) is {answer} ({n['en']}).",
                }
                self.add(kind, level, self.literal(level, word, answer),
                         f"<u>{word}</u>（{yomi}）", answer, self.rng.sample(pool, 3), ex, word)

    # -- 誤字訂正 from the homophone bank

    def context(self) -> None:
        """文脈規定 from the example tables: the bracketed word becomes the blank."""
        jlpt = self.word_levels
        for ex in parse_example_tables(CURATED):
            level = jlpt.get((ex.surface, ex.reading))
            if not ex.distractors or level is None:
                continue
            entries = [(ex.form, ex.surface, self.gloss(ex.surface, ex.reading)),
                       *((shown, base, self.everyday_gloss(base)) for shown, base in ex.distractors)]
            if any(found is None for *_, found in entries):
                self.skipped.append(f"{level} context: {ex.text!r} — no meaning")
                continue
            head, tail = ex.text.split(ex.form, 1) if ex.text.count(ex.form) == 1 else (None, None)
            if head is None:
                self.skipped.append(f"{level} context: {ex.text!r} — word appears twice")
                continue

            def brief(meaning: str) -> str:
                return re.split(r"[;；。]", meaning)[0].strip()

            def say(lang: str, answer: str, sentence: str, others: str, sep: str, colon: str) -> str:
                (form, base, (reading, m)), *wrong = entries
                line = f"{answer}{colon}{base}（{reading}）— {brief(m[lang])}"
                if lang != "ja":
                    line += f"\n{sentence}{colon}{ex.translations[lang]}"
                listed = sep.join(f"{b}（{brief(g[1][lang])}）" for _, b, g in wrong)
                return f"{line}\n{others}{colon}{listed}"
            # The question's own level places it on a paper, so any kanji will do.
            literal = self.literal(level, ex.surface) or next(
                (c for c in ex.surface if c in self.levels), None)
            self.add("context", level, literal, f"{head}（　　）{tail}",
                     ex.form, [shown for shown, _ in ex.distractors], {
                         "ko": say("ko", "정답", "문장", "다른 보기", "·", ": "),
                         "ja": say("ja", "正解", "", "ほかの選択肢", "、", "："),
                         "zh": say("zh", "正确答案", "句子", "其他选项", "、", "："),
                         "en": say("en", "Answer", "Sentence", "Other options", ", ", ": ")})

    def goji_from_homophones(self) -> None:
        bank = [json.loads(line) for line in
                (ROOT / "sources/kanken_doonkun_questions.jsonl").read_text("utf-8").splitlines()
                if line.strip()]
        by_sound: dict[tuple[str, str], set[str]] = defaultdict(set)
        for q in bank:
            by_sound[(q["level"], re.search(r"<u>(.*?)</u>", q["prompt"]).group(1))] |= set(q["options"])
        order = list(bank)
        self.rng.shuffle(order)
        made: Counter[str] = Counter()
        used: set[tuple[str, str]] = set()
        for q in order:
            level = q["level"]
            if level not in ("4級", "3級", "準2級", "2級") or made[level] >= GOJI_PER_LEVEL:
                continue
            sound = re.search(r"<u>(.*?)</u>", q["prompt"]).group(1)
            if not re.fullmatch(r"[ァ-ヶー]+", sound):
                continue
            head = re.match(r"正解：(.) —「(.+?)」（(.+?)）", q["explanations"]["ja"])
            if not head:
                continue
            right, word, reading = head.groups()
            found = self.gloss(word, reading)
            if len(word) < 2 or not all(KANJI.match(c) for c in word) or not found:
                continue
            if word.count(right) != 1 or (level, word) in used or right != q["options"][q["answer"]]:
                continue
            wrongs = [o for o in q["options"] if o != right]
            # The slip should look plausible: prefer a homophone that resembles it.
            near = self.similar.get(right, [])
            wrongs.sort(key=lambda o: near.index(o) if o in near else 99)
            slip = wrongs.pop(0)
            bad = word.replace(right, slip)
            at = word.index(right)
            before, after = q["prompt"].split(f"<u>{sound}</u>", 1)
            if not (before.endswith(word[:at]) and after.startswith(word[at + 1:])):
                continue
            before, after = before[:len(before) - at], after[len(word) - at - 1:]
            if right in before + after:
                continue
            extra = sorted(c for c in by_sound[(level, sound)]
                           if c not in q["options"] and word.replace(right, c) not in self.words)
            extra += [c for c in near if c not in q["options"] and self.levels.get(c, set()) & {
                "10級", "9級", "8級", "7級", "6級", "5級", level}
                and word.replace(right, c) not in self.words]
            if not extra:
                continue
            tails = {}
            for lang, prefix in (("ko", "문장:"), ("zh", "句意："), ("en", "Sentence:")):
                tails[lang] = next((l for l in q["explanations"][lang].splitlines()
                                    if l.startswith(prefix)), "")
            sentence = f"{before}<u>{bad}</u>{after}"
            self.add_goji(level, right if level in self.levels[right] else None, sentence, bad, word,
                          right, [*wrongs, extra[0]], reading, found[1], tails)
            used.add((level, word))
            made[level] += 1


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--db", type=Path, default=DEFAULT_DB)
    args = parser.parse_args()
    b = Builder(args.db)
    for path in sorted((ROOT / "sources").glob("*_questions.jsonl")):
        if path == OUT:
            continue
        for line in path.read_text("utf-8").splitlines():
            if line.strip():
                q = json.loads(line)
                b.seen.add((q["kind"], q["prompt"]))
    b.kousei(); b.kotowaza(); b.jukujikun()
    b.reading_in_context("hyogai"); b.reading_in_context("passage")
    b.goselect(); b.goji_curated(); b.gokeisei(); b.iikae(); b.youhou(); b.taigi()
    b.goji_from_homophones()
    b.context()  # last, so the questions above keep their row ids
    OUT.write_text("".join(json.dumps(q, ensure_ascii=False) + "\n" for q in b.out), "utf-8")
    counts = Counter((q["kind"], q["level"]) for q in b.out)
    for (kind, level), n in sorted(counts.items()):
        print(f"  {kind} {level}: {n}")
    print(f"wrote {len(b.out)} → {OUT.relative_to(ROOT)}; skipped {len(b.skipped)}")
    for line in b.skipped:
        print("  skipped", line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
