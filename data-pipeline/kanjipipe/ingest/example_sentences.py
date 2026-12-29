"""This project's own example sentences and its corrections to Tatoeba's."""
from __future__ import annotations

import json
import sqlite3
from dataclasses import dataclass
from pathlib import Path


@dataclass(frozen=True)
class ExampleRow:
    surface: str
    reading: str
    text: str
    translations: dict[str, str]
    form: str = ""                      # the word as inflected in the text
    distractors: tuple[tuple[str, str], ...] = ()   # (shown form, dictionary form)


def parse_example_tables(directory: str | Path) -> list[ExampleRow]:
    """`curated/examples_*.tsv`; the format is in scripts/check_example_sentences.py."""
    rows: list[ExampleRow] = []
    for path in sorted(Path(directory).glob("examples_*.tsv")):
        for line in path.read_text("utf-8").splitlines():
            if not line.strip() or line.startswith("#"):
                continue
            surface, reading, marked, ko, zh, en, wrong = (c.strip() for c in line.split("\t"))
            form = marked[marked.index("[") + 1:marked.index("]")]
            options = tuple(
                (shown.strip(), (base or shown).strip())
                for shown, _, base in (o.partition("=") for o in wrong.split("|"))
            ) if wrong != "-" else ()
            rows.append(ExampleRow(surface, reading, marked.replace("[", "").replace("]", ""),
                                   {"ko": ko, "zh": zh, "en": en}, form, options))
    return rows


def parse_kanji_examples(directory: str | Path) -> list[ExampleRow]:
    """`curated/kanji_examples_*.tsv`: rare kanji that no dictionary word covers."""
    rows: list[ExampleRow] = []
    for path in sorted(Path(directory).glob("kanji_examples_*.tsv")):
        for line in path.read_text("utf-8").splitlines():
            if line.strip() and not line.startswith("#"):
                literal, text, ko, zh, en = (c.strip() for c in line.split("\t"))
                rows.append(ExampleRow(literal, "", text, {"ko": ko, "zh": zh, "en": en}))
    return rows


def parse_context_sentences(path: str | Path) -> list[ExampleRow]:
    rows = []
    for line in Path(path).read_text("utf-8").splitlines():
        if line.strip():
            o = json.loads(line)
            rows.append(ExampleRow(o["word"], o["reading"], o["sentence"], o["translations"], o["word"]))
    return rows


def load_examples(conn: sqlite3.Connection, sources: str | Path) -> dict[str, int]:
    """Everything this project does to example sentences, in order. Safe to repeat."""
    from kanjipipe.loader import (
        drop_sentences, fix_sentence_translations, load_authored_sentences,
        load_sentence_words, rate_sentences, remove_authored_sentences,
        unlink_unhelpful_examples)

    sources = Path(sources)
    remove_authored_sentences(conn)
    blocklist, fixes_path = sources / "curated/sentence_blocklist.txt", sources / "curated/sentence_fixes.tsv"
    dropped = drop_sentences(conn, {
        line for line in blocklist.read_text("utf-8").splitlines()
        if line and not line.startswith("#")}) if blocklist.exists() else 0
    fixes = {}
    if fixes_path.exists():
        for line in fixes_path.read_text("utf-8").splitlines():
            if line and not line.startswith("#"):
                lang, text, better = line.split("\t")
                fixes[text, lang] = better
    fixed = fix_sentence_translations(conn, fixes)
    conn.execute("DELETE FROM sentence_word")
    context = sources / "context_sentences.jsonl"
    # Tables first: written for a learner of that JLPT level.
    examples = parse_example_tables(sources / "curated") + (
        parse_context_sentences(context) if context.exists() else []) + (
        parse_kanji_examples(sources / "curated"))
    covered = load_authored_sentences(conn, examples)
    load_sentence_words(conn)
    rate_sentences(conn)
    unlink_unhelpful_examples(conn)
    return {"dropped": dropped, "fixed": fixed, "authored": len(examples), "words covered": covered}
