#!/usr/bin/env python3
"""Refresh the repository-owned content of an already-built kanji.sqlite.

A from-scratch build needs KANJIDIC2, JMdict and Tatoeba at the exact bytes
fetch_sources.sh pins, and those publishers only serve a mutable "latest"
snapshot — once they move on, the pinned build cannot be reproduced, and a
rebuild against the new snapshot shifts word ids out from under the gloss
files. Everything this project authors itself does not depend on those
snapshots, so it can be reloaded into the shipped database in place:

* the question banks (every *_questions.jsonl, same order as build_db),
* the 四字熟語 and 対義語・類義語 tables,
* the dictionary: every word, its meanings and its example sentence
  (sources/dictionary), with the JLPT vocabulary levels.

Then it runs the same content gates build_db does for those tables.

Usage:
    python scripts/refresh_db.py [--db ../app/Sources/DictionaryClient/Resources/kanji.sqlite]
"""
from __future__ import annotations

import argparse
import json
import shutil
import sqlite3
import tempfile
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from kanjipipe.build_db import RESOURCE_DIR  # noqa: E402
from kanjipipe.ingest.dictionary import (  # noqa: E402
    load_dictionary, load_yojijukugo, parse_entries, parse_kanji_words)
from kanjipipe.ingest.jlpt_questions import parse_jlpt_questions  # noqa: E402
from kanjipipe.ingest.jlpt_vocab import parse_jlpt_vocab  # noqa: E402
from kanjipipe.ingest.kanjivg_parts import parse_kanjivg_parts  # noqa: E402
from kanjipipe.similar import load_similar  # noqa: E402
from kanjipipe.loader import (  # noqa: E402
    drop_final_stops, load_jlpt_questions, load_kanji_parts, load_radical_reference,
    load_taigirui, rate_sentences)
from kanjipipe.validate import (  # noqa: E402
    question_defects, radical_reference_defects, starved_sections)

QUESTION_FILES = (  # build_db's load order; INSERT OR IGNORE keeps the first
    "sources/jlpt_questions.jsonl",
    "sources/kanken_advanced_questions.jsonl",
    "sources/kanken_doonkun_questions.jsonl",
    "sources/kanken_shikibetsu_questions.jsonl",
    "sources/kanken_derived_questions.jsonl",
    "sources/kanken_authored_questions.jsonl",
    "sources/kanken_rare_kun_questions.jsonl",
    # Last, so every older question keeps its row id (오답노트 stores those).
    "sources/kanken_curated_questions.jsonl",
)


def ensure_kanji_part_columns(conn: sqlite3.Connection) -> None:
    columns = {row[1] for row in conn.execute("PRAGMA table_info(kanji)")}
    for name in ("radical_form", "parts"):
        if name not in columns:
            conn.execute(f"ALTER TABLE kanji ADD COLUMN {name} TEXT")


def ensure_radical_reference_table(conn: sqlite3.Connection) -> None:
    # The shipped DB predates this table, so create it before reloading.
    conn.execute("""
        CREATE TABLE IF NOT EXISTS radical_reference (
            number     INTEGER PRIMARY KEY,
            glyph      TEXT NOT NULL,
            strokes    INTEGER NOT NULL,
            name_ja    TEXT NOT NULL,
            meaning_ja TEXT NOT NULL,
            meaning_ko TEXT NOT NULL,
            meaning_zh TEXT NOT NULL,
            meaning_en TEXT NOT NULL
        )
    """)


def ensure_word_jlpt_column(conn: sqlite3.Connection) -> None:
    columns = {row[1] for row in conn.execute("PRAGMA table_info(word)")}
    if "jlpt_level" not in columns:
        conn.execute("ALTER TABLE word ADD COLUMN jlpt_level TEXT")
    conn.execute(
        "CREATE INDEX IF NOT EXISTS idx_word_jlpt_level ON word(jlpt_level)")


def ensure_sentence_columns(conn: sqlite3.Connection) -> None:
    columns = {row[1] for row in conn.execute("PRAGMA table_info(sentence)")}
    if "origin" not in columns:
        conn.execute("ALTER TABLE sentence ADD COLUMN origin TEXT")
    if "difficulty" not in columns:
        conn.execute("ALTER TABLE sentence ADD COLUMN difficulty INTEGER NOT NULL DEFAULT 0")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--db", default=str(RESOURCE_DIR / "kanji.sqlite"))
    parser.add_argument("--jlpt-vocab", default=str(ROOT / "sources/jlpt_vocab"))
    # KanjiVG is pinned to a release, so its parts can be refreshed in place.
    parser.add_argument("--kanjivg", default=str(ROOT / "sources/kanjivg.xml"))
    args = parser.parse_args()

    # Work on a copy so a failed gate leaves the shipped database untouched.
    work = Path(tempfile.mkdtemp()) / "kanji.sqlite"
    shutil.copyfile(args.db, work)
    conn = sqlite3.connect(work)
    try:
        ensure_word_jlpt_column(conn)
        ensure_kanji_part_columns(conn)
        if Path(args.kanjivg).exists():
            with_parts = load_kanji_parts(conn, parse_kanjivg_parts(args.kanjivg))
            print(f"kanji with a radical form: {with_parts}")
        print(f"look-alike pairs: {load_similar(conn)}")

        # KANJIDIC writes powers of ten as "10**8" and has a few senses that are
        # bare punctuation ("?", "-"); show them the way a reader expects.
        sup = str.maketrans("0123456789", "⁰¹²³⁴⁵⁶⁷⁸⁹")
        for gid, text in conn.execute(
                "SELECT id, text FROM gloss WHERE lang = 'en' AND text GLOB '10[*][*]*'").fetchall():
            conn.execute("UPDATE gloss SET text = ? WHERE id = ?",
                         ("10" + text[4:].translate(sup), gid))
        conn.execute("DELETE FROM gloss WHERE lang = 'en' AND text IN ('?', '-')")

        ensure_sentence_columns(conn)
        dictionary = ROOT / "sources/dictionary"
        meanings = [line.split("\t") for line in
                    (dictionary / "kanji_meanings.tsv").read_text("utf-8").splitlines()
                    if line and not line.startswith("#")]
        ids = dict(conn.execute("SELECT literal, id FROM kanji"))
        for literal, *texts in meanings:
            for lang, text in zip(("ja", "zh"), texts, strict=True):
                conn.execute("DELETE FROM gloss WHERE kanji_id = ? AND lang = ?", (ids[literal], lang))
                conn.execute("INSERT INTO gloss (kanji_id, lang, text) VALUES (?, ?, ?)", (ids[literal], lang, text))
        print(f"kanji meanings rewritten: {len(meanings)}")
        print(f"dictionary: {load_dictionary(conn, parse_kanji_words(dictionary / 'kanji_words.tsv'), parse_entries(dictionary), parse_jlpt_vocab(args.jlpt_vocab))}")
        rate_sentences(conn)
        print(f"final stops dropped from meanings: {drop_final_stops(conn)}")

        conn.execute("DELETE FROM jlpt_question")
        for rel in QUESTION_FILES:
            path = ROOT / rel
            if path.exists():
                load_jlpt_questions(conn, parse_jlpt_questions(path))

        # Removed after loading, so every other question keeps its id.
        blocked = [line.replace("\\n", "\n") for line in
                   (ROOT / "sources/curated/question_blocklist.txt").read_text("utf-8").splitlines()
                   if line and not line.startswith("#")]
        dropped = sum(conn.execute("DELETE FROM jlpt_question WHERE prompt = ?", (text,)).rowcount
                      for text in blocked)
        print(f"questions dropped: {dropped} of {len(blocked)} listed")

        load_yojijukugo(conn, json.loads(
            (RESOURCE_DIR / "yojijukugo.source.json").read_text("utf-8")))
        conn.execute("DELETE FROM taigirui")
        load_taigirui(conn, RESOURCE_DIR / "taigirui.source.json")
        ensure_radical_reference_table(conn)
        conn.execute("DELETE FROM radical_reference")
        load_radical_reference(conn, RESOURCE_DIR / "radical_reference.source.json")
        conn.commit()

        questions = conn.execute("SELECT COUNT(*) FROM jlpt_question").fetchone()[0]
        yoji = conn.execute("SELECT COUNT(*) FROM yojijukugo").fetchone()[0]
        pairs = conn.execute("SELECT COUNT(*) FROM taigirui").fetchone()[0]
        tagged = conn.execute("SELECT COUNT(*) FROM word WHERE jlpt_level IS NOT NULL").fetchone()[0]
        print(f"words tagged with a JLPT level: {tagged}")
        print(f"questions: {questions}  四字熟語: {yoji}  対義・類義: {pairs}")

        failed = False
        starved = starved_sections(conn)
        if starved:
            failed = True
            print("starved sections:")
            for line in starved:
                print("  " + line)
        defects = question_defects(conn)
        if defects:
            failed = True
            for name, cases in defects.items():
                print(f"{name}: {len(cases)}")
                for case in cases[:5]:
                    print("  " + case)
        radical_problems = radical_reference_defects(conn)
        if radical_problems:
            failed = True
            print(f"radical reference: {len(radical_problems)}")
            for line in radical_problems[:5]:
                print("  " + line)
        if failed:
            print(f"not written; the refreshed copy is at {work}")
            return 1
        conn.execute("VACUUM")
    finally:
        conn.close()
    shutil.move(work, args.db)
    print(f"OK — wrote {args.db}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
