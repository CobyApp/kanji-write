<img src="docs/assets/icon.png" width="88" alt="MyKanji app icon">

# MyKanji · 마이칸지 · マイカンジ · 我的汉字

An iPhone, iPad, Mac and Apple Watch app for learning Japanese kanji from pictures.
Each drawing turns into its kanji, and exam-style questions check what stuck.
It covers the JLPT (N5 to N1) and the Kanji Kentei (漢検, 10級 to 1級).

[App Store](https://apps.apple.com/app/id6799805872) ·
[Website and support](https://cobyapp.github.io/kanji-write/) ·
[Privacy policy](https://cobyapp.github.io/kanji-write/privacy.html)

<p>
<img src="docs/assets/en-01-home.webp" width="19%" alt="Home screen with today's kanji">
<img src="docs/assets/en-03-study.webp" width="19%" alt="A study card where 本 is written over a drawing of a tree">
<img src="docs/assets/en-04-write.webp" width="19%" alt="Writing practice, checked stroke by stroke">
<img src="docs/assets/en-08-question.webp" width="19%" alt="A JLPT question with its explanation">
<img src="docs/assets/en-06-watch.webp" width="19%" alt="Kanji cards and a picture quiz on Apple Watch">
</p>

## Features

- **Pictures:** a drawing and a one-line story for every JLPT and jōyō kanji.
- **Daily study:** a few new kanji a day, with a final recall at the end.
- **Writing:** trace, then write from the starting dots, then from memory. A
  wrong stroke is pointed out right away.
- **Questions and mock exams:** answer by choosing, typing or handwriting, and
  check each answer as you go or mark everything at the end.
- **Quiz notifications:** answer from the notification, without opening the app.
- **Dictionary:** kanji, words and four-character idioms in one search, with a
  wordbook for the ones to keep.
- **Mac:** the same app (Mac Catalyst) with number keys for answers, Return for
  next, Esc to close, ⌘F to search.
- **Widgets and Apple Watch:** a new kanji every hour, plus quizzes on the wrist.

Everything is bundled and works offline, with no account. Study history stays on
the learner's devices and in their own iCloud, which keeps iPhone, iPad and
Mac in step (from 2.0.0).

## What's in the database

These numbers are counted from the shipped database and picture file.

| | |
|---|---|
| Pictures with stories | 2,383 |
| Kanji | 6,053 across the twelve 漢検 levels |
| Words | 19,409, of which 6,156 have a JLPT level |
| Example sentences | 19,400 |
| Four-character idioms (四字熟語) | 1,501 |
| Practice questions | 21,038, each with an explanation |
| Languages | Korean, Japanese, English, Simplified Chinese |

## Repository layout

```
app/            iOS, watchOS and widget app (Tuist, SwiftUI, TCA, GRDB, PencilKit)
data-pipeline/  Python pipeline for the dictionary, the questions and the pictures
docs/           the website (GitHub Pages) and design notes
```

`app/Sources/DictionaryClient/Resources/kanji.sqlite` is stored in Git LFS, so
run `git lfs install` once before cloning.

### app/

| Modules | What they hold |
|---|---|
| `KanjiApp`, `AppFeature` | app entry, Home, dictionaries, picture gallery, onboarding |
| `Worksheet`, `Practice`, `WritingCanvas` | daily study, practice, stroke-by-stroke writing |
| `TestMode` | question practice and mock exams |
| `KanjiDetail`, `KanjiListFeature` | kanji pages and lists |
| `Review`, `Reminders` | spaced repetition, wordbook, quiz notifications |
| `PictureArt` | the drawings, shared by the app, the widgets and the Watch |
| `KanjiWidget`, `KanjiWatch`, `KanjiWatchWidget`, `WidgetShared` | widgets and the Apple Watch app |
| `DictionaryClient`, `SharedModels`, `DesignSystem` | database access, models and strings, colours and fonts |

Building needs Xcode 26 or later and [Tuist](https://tuist.dev). The Xcode
project is generated, not checked in. Run this after cloning, after changing
`Project.swift`, and after adding or removing files:

```bash
app/Scripts/generate.sh
```

Every push to `master` runs the tests. Pushing a `v*` tag uploads a TestFlight
build; see [docs/ci-deploy.md](docs/ci-deploy.md).

### data-pipeline/

The dictionary, the questions and the pictures are edited as text files, then
built into the app's resources:

| Edit | Then run, in `data-pipeline/` |
|---|---|
| words, meanings, example sentences: `sources/dictionary/*.tsv` | `python scripts/refresh_db.py` |
| question banks: `sources/*_questions.jsonl` | `python scripts/refresh_db.py` |
| drawings and stories: `pictures/*.art`, `pictures/stories*.tsv` | `python scripts/build_pictures.py` |

`refresh_db.py` updates the shipped `kanji.sqlite` in place. It stops if a
question is malformed or an exam section has too few questions. Run the tests
with `pytest`.

`python -m kanjipipe.build_db` builds the database from scratch. It needs the
exact KANJIDIC2, JMdict and Tatoeba snapshots pinned in
`scripts/fetch_sources.sh`. Their publishers only offer the latest version, so
those snapshots may no longer be available.

### docs/

`index.html` and `privacy.html` are plain HTML with all four languages in the
page. Pushing to `master` publishes them.

## Data sources

The pictures, stories, word meanings and example sentences were made for this
app. It also uses the data below, credited on the website.

| Source | Used for | Licence |
|---|---|---|
| [KANJIDIC2](https://www.edrdg.org/wiki/index.php/KANJIDIC_Project), [JMdict](https://www.edrdg.org/jmdict/j_jmdict.html) | kanji details, readings, word relations | [EDRDG](https://www.edrdg.org/edrdg/licence.html) (CC BY-SA 4.0) |
| [KanjiVG](https://kanjivg.tagaini.net/) | stroke order | CC BY-SA 3.0 |
| [Tatoeba](https://tatoeba.org/) | sentences in some practice questions | CC BY 2.0 FR |
| [Unihan](https://www.unicode.org/charts/unihan.html) | kanji details | [Unicode](https://www.unicode.org/license.txt) |
| [open-anki-jlpt-decks](https://github.com/jamsinclair/open-anki-jlpt-decks) | JLPT word levels | MIT |
| [Japanese WordNet](https://bond-lab.github.io/wnja/) (NICT) | synonyms (類義語) | [NICT WordNet licence](https://github.com/omwn/omw-data/blob/main/wns/jpn/LICENSE) |

The bundled fonts (Zen Maru Gothic, Jua, ZCOOL KuaiLe, Klee One) are under the
SIL Open Font License.

## Licence

The source in this repository is not currently released under an open licence.
The data above stays under its own licences.

MyKanji is not affiliated with the organizers of the JLPT or the Kanji Kentei.
