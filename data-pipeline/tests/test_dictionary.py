import sqlite3
from pathlib import Path

from kanjipipe.ingest.dictionary import Entry, load_dictionary, load_yojijukugo, parse_entries, parse_kanji_words
from kanjipipe.schema import DDL


def entry(surface, reading, text):
    return Entry(surface, reading, dict(ko="뜻", ja="意味", zh="意思", en="sense"), text,
                 dict(ko="문장", zh="句子", en="Sentence"))


def database():
    conn = sqlite3.connect(":memory:")
    conn.executescript(DDL)
    for i, k in enumerate("距離山", 1):
        conn.execute("INSERT INTO kanji (id, literal, codepoint, stroke_count) VALUES (?, ?, ?, 1)", (i, k, ord(k)))
    columns = {row[1] for row in conn.execute("PRAGMA table_info(word)")}
    if "jlpt_level" not in columns:
        conn.execute("ALTER TABLE word ADD COLUMN jlpt_level TEXT")
    if "origin" not in {row[1] for row in conn.execute("PRAGMA table_info(sentence)")}:
        conn.execute("ALTER TABLE sentence ADD COLUMN origin TEXT")
    conn.execute("INSERT INTO word (id, surface, reading_kana) VALUES (7, '距離', 'きょり'), (8, '山桜', 'やまざくら')")
    conn.execute("INSERT INTO word_gloss (word_id, lang, text) VALUES (8, 'ko', '산벚나무')")
    return conn


def test_replaces_everything_but_keeps_ids_and_saved_words():
    conn = database()
    kanji_words = {"距": [("距離", "きょり")], "山": [("山", "やま")]}
    entries = [entry("距離", "きょり", "駅まで距離がある。"), entry("山", "やま", "山に登る。")]
    for _ in range(2):   # repeating changes nothing
        load_dictionary(conn, kanji_words, entries, {("山", "やま"): "N5"})
        assert conn.execute("SELECT id, surface, jlpt_level FROM word ORDER BY id").fetchall() == [
            (7, "距離", None), (9, "山", "N5")]
        assert conn.execute("SELECT id, surface, ko FROM retired_word").fetchall() == [(8, "山桜", "산벚나무")]
        assert conn.execute("SELECT kanji_id, word_id, rank FROM kanji_word ORDER BY 1").fetchall() == [
            (1, 7, 0), (3, 9, 0)]
        assert conn.execute("SELECT COUNT(*) FROM sentence").fetchone()[0] == 2


def test_yoji_keep_their_id():
    conn = database()
    row = dict(reading="よみ", meaningJa="a", meaningKo="b", meaningZh="c", meaningEn="d", level="5級")
    load_yojijukugo(conn, [dict(row, yoji="一石二鳥"), dict(row, yoji="十人十色"), dict(row, yoji="意気揚揚")])
    load_yojijukugo(conn, [dict(row, yoji="十人十色", exampleJa="例"), dict(row, yoji="自画自賛"), dict(row, yoji="意気揚々")])
    assert conn.execute("SELECT id, yoji, example_ja FROM yojijukugo ORDER BY id").fetchall() == [
        (2, "十人十色", "例"), (3, "意気揚々", None), (4, "自画自賛", None)]


def test_parsing(tmp_path):
    (tmp_path / "kanji_words.tsv").write_text("距\t距離[きょり]|遠距離[えんきょり]\n", "utf-8")
    (tmp_path / "entries_01.tsv").write_text(
        "歩く\tあるく\t걷다\t足で進む\t走路\tto walk\t駅まで[歩い]て行く。\t역까지 걸어간다.\t走到车站。\tI walk to the station.\n", "utf-8")
    assert parse_kanji_words(tmp_path / "kanji_words.tsv") == {"距": [("距離", "きょり"), ("遠距離", "えんきょり")]}
    assert parse_entries(tmp_path)[0].sentence == "駅まで歩いて行く。"


def test_every_taught_kanji_has_words_and_a_meaning():
    source = Path(__file__).resolve().parents[1] / "sources/dictionary"
    rows = [line.split("\t") for line in (source / "kanji_meanings.tsv").read_text(encoding="utf-8").splitlines()
            if line and not line.startswith("#")]
    assert all(len(row) == 3 and all(cell.strip() for cell in row) for row in rows)
    kanji = [row[0] for row in rows]
    assert len(kanji) == len(set(kanji)) == 2383
