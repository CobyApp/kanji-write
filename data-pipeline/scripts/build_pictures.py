"""Build the hand-drawn memory pictures the app shows for a kanji.

Every picture is drawn in the 109x109 space of the KanjiVG strokes, so the
strokes land exactly on the drawing: 山's three peaks sit under its three
vertical strokes. Sources are `pictures/*.art`, one drawing per `@`:

    @山 sky                 kanji, background colour
    c x y r fill            circle
    e x y rx ry fill        ellipse
    r x y w h radius fill   rounded rectangle
    p fill d...             filled path (absolute M L C Q Z)
    l colour width d...     stroked path
    k n width colour        thick line along the kanji's own n-th stroke
    f x y scale             little face (eyes and smile)
    u name x y w h          a prop, or another kanji's drawing, fitted into a box

A prop is `@=name`: something drawn once in its own 109x109 square and used in
many pictures (a wave for 氵, a person for 亻). It is not a picture itself.

`stories.tsv` (and `stories-*.tsv`) holds the one-line story per kanji: kanji, en, ko, ja, zh.

`builds.txt` lists kanji that are put together from drawn ones (明 = 日 + 月).

    python3 scripts/build_pictures.py [--sheet out.svg [--only 山川]]
"""
from __future__ import annotations

import argparse
import csv
import json
import re
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCES = ROOT / "pictures"
RESOURCES = ROOT.parent / "app" / "Sources"
DB = RESOURCES / "DictionaryClient" / "Resources" / "kanji.sqlite"
OUT = RESOURCES / "PictureArt" / "Resources" / "pictures.dat"
INDEX = OUT.with_name("pictures-index.json")

COLOURS = {
    "sky": "8AC2FF", "pink": "FF93BA", "yellow": "FFD94F", "mint": "78DEB5",
    "violet": "BDA8FF", "coral": "FFA57F", "ink": "22232A", "white": "FFFFFF",
    "cream": "FFF4DC", "brown": "B57B52", "bark": "8A5A3B", "green": "43C088",
    "leaf": "2E9E6E", "red": "F2545B", "orange": "FF8A3D", "blue": "4F8DF5",
    "navy": "44539C", "grey": "B4B7C4", "stone": "8D91A3", "pale": "E7E8F0",
    "skin": "FFD9BD", "blush": "FFB3A0", "lime": "B5E655", "gold": "F5B82E",
}
K = 0.5523


def n(v: float) -> str:
    return f"{v:.1f}".rstrip("0").rstrip(".")


def ellipse(x: float, y: float, a: float, b: float) -> str:
    p, q = a * K, b * K
    pts = [(x + a, y + q, x + p, y + b, x, y + b), (x - p, y + b, x - a, y + q, x - a, y),
           (x - a, y - q, x - p, y - b, x, y - b), (x + p, y - b, x + a, y - q, x + a, y)]
    return f"M{n(x + a)},{n(y)}" + "".join("C" + ",".join(map(n, c)) for c in pts) + "Z"


def rounded(x: float, y: float, w: float, h: float, r: float) -> str:
    r = min(r, w / 2, h / 2)
    k = r * (1 - K)
    X, Y = x + w, y + h
    f = lambda *v: ",".join(map(n, v))
    return (f"M{f(x + r, y)}L{f(X - r, y)}C{f(X - k, y, X, y + k, X, y + r)}L{f(X, Y - r)}"
            f"C{f(X, Y - k, X - k, Y, X - r, Y)}L{f(x + r, Y)}C{f(x + k, Y, x, Y - k, x, Y - r)}"
            f"L{f(x, y + r)}C{f(x, y + k, x + k, y, x + r, y)}Z")


def absolute(d: str) -> str:
    """Rewrite an absolute M/L/C/Q/Z path as M/L/C/Z with rounded numbers."""
    out, cur = [], (0.0, 0.0)
    for op, body in re.findall(r"([MLCQZ])([^MLCQZ]*)", d):
        v = [float(t) for t in re.findall(r"-?\d*\.?\d+", body)]
        size = {"M": 2, "L": 2, "C": 6, "Q": 4, "Z": 0}[op]
        if op == "Z":
            out.append("Z")
            continue
        if not v or len(v) % size:
            raise ValueError(f"bad path segment {op}{body!r}")
        for i in range(0, len(v), size):
            s = v[i:i + size]
            if op == "Q":
                (x0, y0), (qx, qy, x, y) = cur, s
                s = [x0 + 2 / 3 * (qx - x0), y0 + 2 / 3 * (qy - y0),
                     x + 2 / 3 * (qx - x), y + 2 / 3 * (qy - y), x, y]
            out.append(("C" if op == "Q" else op) + ",".join(map(n, s)))
            cur = (s[-2], s[-1])
    if re.search(r"[^MLCQZ\d\s.,-]", d):
        raise ValueError(f"unsupported path {d!r}")
    return "".join(out)


def face(x: float, y: float, s: float) -> list[dict]:
    return [
        {"d": ellipse(x - 6 * s, y, 1.7 * s, 2.2 * s), "f": COLOURS["ink"]},
        {"d": ellipse(x + 6 * s, y, 1.7 * s, 2.2 * s), "f": COLOURS["ink"]},
        {"d": absolute(f"M{x - 2.6 * s} {y + 2.6 * s}Q{x} {y + 5.6 * s} {x + 2.6 * s} {y + 2.6 * s}"),
         "s": COLOURS["ink"], "w": round(1.4 * s, 1)},
    ]


def fitted(shape: dict, x: float, y: float, w: float, h: float) -> dict:
    """The shape moved from the whole square into a box."""
    if "k" in shape:
        raise ValueError("a drawing with k strokes cannot be used inside another")
    a, b = w / 109, h / 109
    out = dict(shape, d=re.sub(
        r"(-?[\d.]+),(-?[\d.]+)",
        lambda m: f"{n(x + float(m[1]) * a)},{n(y + float(m[2]) * b)}", shape["d"]))
    if "w" in shape:
        out["w"] = round(max(shape["w"] * (abs(a * b) ** 0.5), 0.8), 1)
    return out


def parse(strokes) -> dict[str, dict]:
    art: dict[str, dict] = {}
    for path in sorted(SOURCES.glob("*.art")):
        kanji = None
        for no, line in enumerate(path.read_text().splitlines(), 1):
            t = line.split()
            if not t or t[0] == "#":
                continue
            try:
                if t[0].startswith("@"):
                    kanji = t[0][1:]
                    if kanji in art:
                        raise ValueError("drawn twice")
                    art[kanji] = {"bg": "" if kanji.startswith("=") else COLOURS[t[1]], "shapes": []}
                    continue
                shapes = art[kanji]["shapes"]
                if t[0] == "c":
                    x, y, r = map(float, t[1:4])
                    shapes.append({"d": ellipse(x, y, r, r), "f": COLOURS[t[4]]})
                elif t[0] == "e":
                    shapes.append({"d": ellipse(*map(float, t[1:5])), "f": COLOURS[t[5]]})
                elif t[0] == "r":
                    shapes.append({"d": rounded(*map(float, t[1:6])), "f": COLOURS[t[6]]})
                elif t[0] == "p":
                    shapes.append({"d": absolute(" ".join(t[2:])), "f": COLOURS[t[1]]})
                elif t[0] == "l":
                    shapes.append({"d": absolute(" ".join(t[3:])), "s": COLOURS[t[1]], "w": float(t[2])})
                elif t[0] == "k":
                    shapes.append({"k": int(t[1]) - 1, "s": COLOURS[t[3]], "w": float(t[2])})
                    strokes(kanji)[int(t[1]) - 1]
                elif t[0] == "u":
                    used = art.get("=" + t[1]) or art.get(t[1])
                    if not used:
                        raise ValueError(f"{t[1]} is not drawn yet (files are read in name order)")
                    shapes.extend(fitted(s, *map(float, t[2:6])) for s in used["shapes"])
                elif t[0] == "f":
                    shapes.extend(face(*map(float, t[1:4])))
                else:
                    raise ValueError(f"unknown command {t[0]}")
            except Exception as error:
                sys.exit(f"{path.name}:{no}: {line!r}: {error}")
    return art


def pictures(art: dict) -> dict:
    return {k: v for k, v in art.items() if not k.startswith("=")}


def stories() -> dict[str, dict[str, str]]:
    """`stories.tsv` and any `stories-*.tsv` beside it, all with the same columns."""
    out: dict[str, dict[str, str]] = {}
    for path in sorted(SOURCES.glob("stories*.tsv")):
        with path.open() as f:
            for r in csv.DictReader(f, delimiter="\t"):
                if r["kanji"] in out:
                    sys.exit(f"{path.name}: {r['kanji']} has two stories")
                out[r["kanji"]] = {k: (r[k] or "").strip() for k in ("en", "ko", "ja", "zh")}
    return out


# Strokes a kanji has when it is squeezed into a side or a top (水 as 氵).
SQUEEZED = {"水": 3, "手": 3, "草": 3, "心": 3, "犬": 3}


def builds(art, count) -> dict[str, str]:
    out: dict[str, str] = {}
    for line in (SOURCES / "builds.txt").read_text().splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        kanji, parts = line.split()
        missing = [p for p in parts if p not in art]
        if missing:
            sys.exit(f"{kanji}: no drawing for {''.join(missing)}")
        sums = {0}
        for p in parts:
            sums = {s + c for s in sums for c in {count(p), SQUEEZED.get(p, count(p))}}
        if count(kanji) not in sums:
            sys.exit(f"{kanji} has {count(kanji)} strokes, but {'+'.join(parts)} gives {sorted(sums)}")
        out[kanji] = parts
    return out


def sheet(art, strokes, keys, out: Path) -> None:
    """Each drawing twice: alone, and with the kanji on top."""
    cols, c = 8, 120
    rows = -(-len(keys) * 2 // cols)
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{cols * c * 1.6}" height="{rows * c * 1.6}"><g transform="scale(1.6)">']
    for i, key in enumerate(k for k in keys for _ in (0, 1)):
        a = art[key]
        o.append(f'<g transform="translate({i % cols * c + 4},{i // cols * c + 4})">'
                 f'<clipPath id="c{i}"><rect width="109" height="109" rx="22"/></clipPath><g clip-path="url(#c{i})">'
                 f'<rect width="109" height="109" fill="#{a["bg"]}"/>')
        for s in a["shapes"]:
            d = strokes(key)[s["k"]] if "k" in s else s["d"]
            paint = (f'fill="#{s["f"]}"' if "f" in s else
                     f'fill="none" stroke="#{s["s"]}" stroke-width="{s["w"]}" stroke-linecap="round" stroke-linejoin="round"')
            o.append(f'<path d="{d}" {paint}/>')
        if i % 2:
            o += [f'<path d="{d}" fill="none" stroke="#22232A" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>'
                  for d in strokes(key)]
        o.append("</g></g>")
    out.write_text("\n".join(o) + "</g></svg>")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sheet", type=Path)
    ap.add_argument("--only", default="")
    args = ap.parse_args()

    db = sqlite3.connect(DB)
    cache: dict[str, list[str]] = {}

    def strokes(k: str) -> list[str]:
        if k not in cache:
            cache[k] = [r[0] for r in db.execute(
                "SELECT path_d FROM stroke_order s JOIN kanji k ON k.id = s.kanji_id "
                "WHERE k.literal = ? ORDER BY ordinal", (k,))]
        return cache[k]

    everything = parse(strokes)
    art = pictures(everything)
    if args.sheet:
        sheet(art, strokes, [k for k in art if not args.only or k in args.only], args.sheet)
        return
    text = stories()
    if missing := set(art) ^ set(text):
        sys.exit(f"drawing without story, or story without drawing: {''.join(sorted(missing))}")
    if empty := [k for k, v in text.items() if not all(v.values())]:
        sys.exit(f"story missing a language: {''.join(empty)}")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    made = builds(art, lambda k: len(strokes(k)))
    # One JSON object per picture, back to back, and where each one starts: the
    # widget and the Watch then read the one they show, not thousands.
    body, index = bytearray(), {}
    for k in sorted(art):
        entry = json.dumps({**art[k], "strokes": strokes(k), "story": text[k]},
                           ensure_ascii=False, separators=(",", ":"), sort_keys=True).encode()
        index[k] = [len(body), len(entry)]
        body += entry
    OUT.write_bytes(bytes(body))
    # The first hundred or so, all simple everyday kanji: wrong choices for anyone.
    basics = sorted({line.split()[0][1:] for n in "1234" for path in SOURCES.glob(f"{n}-*.art")
                     for line in path.read_text().splitlines() if line.startswith("@")} & set(art))
    INDEX.write_text(json.dumps({"pictures": index, "builds": made, "basics": "".join(basics)},
                                ensure_ascii=False, separators=(",", ":"), sort_keys=True))
    print(f"{len(art)} pictures, {len(made)} builds, {len(body) // 1024} KB")


if __name__ == "__main__":
    main()
