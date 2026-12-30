"""The app's own dictionary: which words each kanji shows, and their entries.

`sources/dictionary/kanji_words.tsv`   kanji <TAB> word[reading]|word[reading]|…
    The words worth learning for the kanji, the most useful first.
`sources/dictionary/entries_*.tsv`     surface reading ko ja zh en sentence ko zh en
    One meaning per language and one example. The word is bracketed exactly as it
    is inflected in the sentence: `駅まで[歩い]て行きます。`
"""
from __future__ import annotations

import re
import sqlite3
from dataclasses import dataclass
from pathlib import Path

WORD = re.compile(r"([^\[\]|]+)\[([^\[\]|]+)\]")


@dataclass(frozen=True)
class Entry:
    surface: str
    reading: str
    glosses: dict[str, str]
    sentence: str
    translations: dict[str, str]


def parse_kanji_words(path: str | Path) -> dict[str, list[tuple[str, str]]]:
    result = {}
    for line in Path(path).read_text("utf-8").splitlines():
        if line.strip() and not line.startswith("#"):
            literal, words = line.split("\t")
            result[literal] = [m.group(1, 2) for m in WORD.finditer(words)]
    return result


def parse_entries(directory: str | Path) -> list[Entry]:
    entries = []
    for path in sorted(Path(directory).glob("entries_*.tsv")):
        for line in path.read_text("utf-8").splitlines():
            if line.strip() and not line.startswith("#"):
                s, r, ko, ja, zh, en, text, tko, tzh, ten = (c.strip() for c in line.split("\t"))
                entries.append(Entry(s, r, {"ko": ko, "ja": ja, "zh": zh, "en": en},
                                     text.replace("[", "").replace("]", ""),
                                     {"ko": tko, "zh": tzh, "en": ten}))
    return entries


def load_dictionary(conn: sqlite3.Connection, kanji_words: dict[str, list[tuple[str, str]]],
                    entries: list[Entry], levels: dict[tuple[str, str], str]) -> dict[str, int]:
    """Replace every word and example sentence with this project's own.

    A word that was already there keeps its id, because the learner's wordbook
    stores ids. Words that are gone move to `retired_word`, which only that
    wordbook reads. Safe to repeat."""
    old: dict[tuple[str, str], int] = {}
    for word_id, surface, reading in conn.execute(
            "SELECT id, surface, reading_kana FROM word ORDER BY id"):
        old.setdefault((surface, reading), word_id)

    conn.executescript("""
        CREATE TABLE IF NOT EXISTS retired_word (
            id INTEGER PRIMARY KEY, surface TEXT NOT NULL, reading_kana TEXT NOT NULL,
            ko TEXT, ja TEXT, zh TEXT, en TEXT);
        CREATE TABLE IF NOT EXISTS kanji_word (
            kanji_id INTEGER NOT NULL REFERENCES kanji(id),
            word_id  INTEGER NOT NULL REFERENCES word(id),
            rank     INTEGER NOT NULL,
            PRIMARY KEY (kanji_id, rank)) WITHOUT ROWID;
        DELETE FROM kanji_word;
    """)
    kept = {old[e.surface, e.reading] for e in entries if (e.surface, e.reading) in old}
    first = "(SELECT text FROM word_gloss g WHERE g.word_id = w.id AND g.lang = '%s' ORDER BY g.id LIMIT 1)"
    gone = [row for row in conn.execute(
        "SELECT w.id, w.surface, w.reading_kana, "
        + ", ".join(first % lang for lang in ("ko", "ja", "zh", "en")) + " FROM word w")
        if row[0] not in kept]
    conn.executemany("INSERT OR REPLACE INTO retired_word VALUES (?, ?, ?, ?, ?, ?, ?)", gone)
    relations = [(a, b, kind) for a, b, kind in conn.execute(
        "SELECT word_id_a, word_id_b, type FROM relation") if a in kept and b in kept]

    top = conn.execute("SELECT MAX(id) FROM (SELECT id FROM word UNION ALL "
                       "SELECT id FROM retired_word)").fetchone()[0] or 0
    for table in ("relation", "sentence_word", "sentence_kanji", "sentence_translation",
                  "sentence", "word_kanji", "word_gloss", "word"):
        conn.execute(f"DELETE FROM {table}")

    kanji_ids = dict(conn.execute("SELECT literal, id FROM kanji"))
    ids: dict[tuple[str, str], int] = {}
    sentences: dict[str, int] = {}
    for e in entries:
        key = (e.surface, e.reading)
        if key in ids:
            raise ValueError(f"entry written twice: {e.surface} {e.reading}")
        if key in old:
            word_id = old[key]
        else:
            top += 1
            word_id = top
        ids[key] = word_id
        conn.execute("INSERT INTO word (id, surface, reading_kana, is_common, jlpt_level) "
                     "VALUES (?, ?, ?, 1, ?)", (word_id, *key, levels.get(key)))
        conn.executemany("INSERT INTO word_gloss (word_id, lang, text) VALUES (?, ?, ?)",
                         [(word_id, lang, e.glosses[lang]) for lang in ("en", "ko", "ja", "zh")])
        literals = [kanji_ids[c] for c in dict.fromkeys(e.surface) if c in kanji_ids]
        conn.executemany("INSERT INTO word_kanji (word_id, kanji_id) VALUES (?, ?)",
                         [(word_id, k) for k in literals])
        if e.sentence not in sentences:
            sentences[e.sentence] = conn.execute(
                "INSERT INTO sentence (text_ja, origin) VALUES (?, 'authored')", (e.sentence,)).lastrowid
            conn.executemany(
                "INSERT INTO sentence_translation (sentence_id, lang, text) VALUES (?, ?, ?)",
                [(sentences[e.sentence], lang, text) for lang, text in e.translations.items()])
        sentence_id = sentences[e.sentence]
        conn.execute("INSERT INTO sentence_word VALUES (?, ?)", (sentence_id, word_id))
        conn.executemany("INSERT OR IGNORE INTO sentence_kanji VALUES (?, ?)",
                         [(sentence_id, k) for k in literals])
    conn.execute(f"DELETE FROM retired_word WHERE id IN (SELECT id FROM word)")
    for literal, words in kanji_words.items():
        conn.executemany("INSERT INTO kanji_word VALUES (?, ?, ?)",
                         [(kanji_ids[literal], ids[w], rank) for rank, w in enumerate(words)])
    conn.executemany("INSERT OR IGNORE INTO relation (word_id_a, word_id_b, type) VALUES (?, ?, ?)",
                     relations)
    conn.commit()
    return {"words": len(ids), "kept ids": len(kept), "retired": len(gone),
            "sentences": len(sentences), "kanji with words": len(kanji_words),
            "relations": len(relations)}


def load_yojijukugo(conn: sqlite3.Connection, entries: list[dict]) -> int:
    """Replace the 四字熟語. Those that stay keep their id (favourites store it)."""
    columns = {row[1] for row in conn.execute("PRAGMA table_info(yojijukugo)")}
    for name in ("example_ja", "example_ko", "example_zh", "example_en"):
        if name not in columns:
            conn.execute(f"ALTER TABLE yojijukugo ADD COLUMN {name} TEXT")
    # 意気揚揚 and 意気揚々 are one idiom in two spellings.
    def spelled_out(yoji: str) -> str:
        return re.sub("(.)々", r"\1\1", yoji)
    old = {spelled_out(yoji): i for yoji, i in conn.execute("SELECT yoji, id FROM yojijukugo")}
    top = max(old.values(), default=0)
    conn.execute("DELETE FROM yojijukugo")
    for e in entries:
        key = spelled_out(e["yoji"])
        if key not in old:
            top += 1
        conn.execute(
            "INSERT INTO yojijukugo (id, yoji, reading, meaning_ja, meaning_ko, meaning_zh, "
            "meaning_en, kanken_level, example_ja, example_ko, example_zh, example_en) "
            "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
            (old.get(key, top), e["yoji"], e["reading"], e["meaningJa"], e["meaningKo"],
             e["meaningZh"], e["meaningEn"], e["level"], e.get("exampleJa"), e.get("exampleKo"),
             e.get("exampleZh"), e.get("exampleEn")))
    conn.commit()
    return len(entries)
