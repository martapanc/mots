# Mots: a Catalan · Italian · English · Spanish dictionary for iPhone

Working name "Mots" (Catalan for "words"). Easy to change.

## Goal

Look up a word in any of the four languages and see its translations into the other three on one screen,
with meanings, part of speech, gender and examples. It should work offline and be fast. Catalan ↔ Italian
should be at least as good as the old Cat–Eng app is for English.

## The key decision: where the words come from

Glosbe is good for Cat–Ita, but it has no public API, and its terms don't allow copying its content into
another app. Its data also mixes curated entries with machine-aligned sentence pairs, which is why it's
patchy. So the app won't scrape Glosbe. It will build its own offline database from open data, and keep
Glosbe one tap away:

| Source | Licence | What it gives |
| --- | --- | --- |
| Wiktionary (machine-readable extracts from kaikki.org / wiktextract) | CC BY-SA | Senses, part of speech, gender, inflections, examples, and translation tables linking the four languages. The main source. |
| Apertium bilingual dictionaries (cat–ita, cat–spa, eng–cat, spa–ita…) | GPL | Many clean word pairs from machine translation. Fills gaps, especially Cat–Ita. |
| Glosbe (live, in the app) | n/a | An "Open in Glosbe" button on every entry and on "no results", opened in an in-app browser. Nothing copied. |

Phase 0 checks how much each source covers before anything is built on it.

## Phase 0: data check (Mac only, no app yet)

- Download the extracts. Tens of MB for the per-language files, a few GB if the full Catalan/Italian
  Wiktionary editions are needed (will ask first).
- Test 200 everyday words plus 50 tricky ones (false friends, idioms, verbs like *enyorar*, *fer-se*), using
  Catalan words you choose. Measure how many get a good Italian translation from each source and from all of
  them together.
- Decision: which sources go in, and whether the coverage is good enough to go on.

## Phase 1: the database (`Packages/MotsCore` plus a Mac build tool)

- A Swift command-line tool merges the sources into one **SQLite** file (about 50 to 150 MB) with full-text
  search (FTS5). Searches ignore accents and case (*cafe* finds *cafè*), and matching is by lemma and
  inflected form (*vaig* → *anar*, *fatto* → *fare*).
- Schema: `entry` (word, lang, part of speech, gender, senses) and `translation` (sense → word in another
  language, source, confidence). When there's no direct Cat–Ita pair it goes through English, marked as
  "indirect" in the app.
- Swift Testing tests for search, inflection lookup and merging.

## Phase 2: the iPhone app (SwiftUI, iOS 26, Liquid Glass)

- One search field and a language chip (auto-detected, tap to change), with results as you type.
- Entry screen: the word with its gender and part of speech, numbered senses, and translations grouped by
  language (Italian, Spanish, English), each tappable to look that word up. Examples, sources, and Open in
  Glosbe.
- History and favourites, stored locally.
- The database ships inside the app, so everything works offline.
- App icon drawn with a Swift script, as for Practica.

## Phase 3: extras (pick later)

- A "Look Up in Mots" share extension, and a widget or Spotlight search.
- Export favourites to Practica as a flashcard deck (CSV in its iCloud folder).
- Catalan verb conjugation tables from Wiktionary (links with verbs.cat / conjugat).
- Your own notes and corrections on entries, kept across database updates.

## Distribution

Ad hoc through Xcode Organizer › Release Testing, as with Practica. Bundle id `com.martacodes.mots`. Credits
and licences (CC BY-SA, GPL) on an About screen.

## Phase 0 results (17 Dec 2026): done, go on

Sources (compressed, about 620 MB in all, in `data/raw/`, not committed): English Wiktionary (all English entries,
and the Catalan entries), Italian Wiktionary, and Apertium cat–ita, spa–cat, eng–cat, eng–ita, spa–ita and
eng–spa. Script: `tools/phase0.py` (about 20 s); word list: `tools/testwords.txt`; per-word output:
`data/phase0-report.tsv`.

| Catalan → | Italian | Spanish | English |
| --- | --- | --- | --- |
| 200 everyday words | 200 | 200 | 200 |
| 51 tricky words, Apertium + Italian Wiktionary only | 41 | 43 | 47 |
| 51 tricky words, with English Wiktionary's tables | **46** | **48** | **50** |

What we learned:

- **English Wiktionary's translation tables are the best source.** Each English meaning lists its Catalan,
  Italian and Spanish words side by side, so the pairs match by meaning. They fixed the hard cases:
  *enyorar* → mancare, *avorrir-se* → annoiarsi, *llevar-se* → alzarsi, *adonar-se* → accorgersi / rendersi
  conto, *anar-se'n* → andarsene, *tafaner* → ficcanaso, *embolic* → casino / confusione.
- **Apertium cat–ita (59k pairs) is a good backup** that covers everyday words well, but its pairs aren't tied to
  meanings and it has errors (*enyorar* → rammaricare, *tafaner* → guardone, *cases* → "cases").
- **Word-by-word pivot through English is unusable:** *enyorar* → "miss" → *signorina*, *poder* → "may" →
  *maggio*. Dropped.
- **Italian Wiktionary** adds little for Catalan (it confirms about a third of everyday words). It could still help
  later for Italian headwords.
- **Still missing (5 of 51):** some set phrases (*tenir ganes*, *fer mandra*, *fer cas*, *tirar endavant*) and
  *enrabiar-se*. Wiktionary has English meanings for some of them, but no Italian.

Decisions for Phase 1:

1. **Keep the meanings.** Store translations under the meaning they belong to (*cap*: head → capo; chief →
   capo; none → nessuno), not as one flat list. That is what makes the app better than Apertium-style lists.
2. **Ranking:** Wiktionary tables first. Apertium pairs are kept, but shown as "other translations" unless a
   Wiktionary table agrees with them. Words that start with "-" (Italian endings like *-rai* listed under *anar*)
   are dropped.
3. **Lookup:** an exact headword wins, then the verb without its pronoun (*fer-se* → *fer*, shown as "see
   *fer*"), then inflected form → base word (*vaig* → *anar*, *nenes* → *nen*).
4. **Headword details** (gender, inflections, examples) for Italian, Spanish and English lookups come from the
   English Wiktionary extracts for those languages: Italian 77 MB and Spanish 103 MB compressed. These are
   downloaded at the start of Phase 1.
5. Gaps get the Open in Glosbe button, and later your own entries (Phase 3).

## Phase 1 results (17 Dec 2026): done

- **Build:** `python3 -I tools/build_db.py data/raw data/mots.sqlite` (about 65 s) writes `data/mots.sqlite`
  (240 MB, not committed). Changed from the plan: the builder is Python, not Swift. It's a one-off Mac step that
  reads 4 GB of JSON, and Python is quicker for that. The app side is Swift.
- **Contents:** 33k Catalan, 162k Italian, 114k Spanish and 78k English headwords; 110k shared meanings
  (English Wiktionary translation tables); 318k plain word pairs (Apertium plus Italian Wiktionary); 1.2M
  inflected forms.
- **Size:** 240 MB, over the 50–150 MB guess. That's the real content: definitions and examples (~60 MB) and
  1.8M searchable words. Already cut: long form notes are abbreviated ("1sg pres ind"), Spanish clitic forms
  (*dámelo*) and English examples are dropped, and the search table is stored sorted so it needs no extra
  index (404 → 240 MB). If it matters on the phone, conjugated forms could be dropped later (verbs would then
  be found only by infinitive).
- **Search:** a sorted index on a folded key (lower case, no accents, no middle dot) instead of FTS5. Prefix
  search over everything takes 1–30 ms. Exact matches come first, then headwords before forms, then by how much
  the dictionary has on the word. Prefixes of 1–2 letters leave out inflected forms. FTS5 can come back if we
  want to search inside definitions.
- **`Packages/MotsCore`** (Swift, no UI): `MotsDictionary.search(_:in:)` and `article(for:in:)`. An article has
  Wiktionary entries (head line, IPA, senses with examples), meanings across the four languages, best first, with
  plain words before labelled ones, and other translations from the word lists, without repeats.
  - It follows forms and pronominal verbs: *vaig* → *anar*, *cases* → *casa*, *fer-se* → *fer*,
    *alzarsi* → *alzare*.
  - It also links a word that is both an entry and a form: *fatto* → also the past participle of *fare*.
- **Checks:** 14 Swift Testing tests on a fixture dictionary (`swift test`). The Swift and Python search keys
  agree on 100,000 random real words. The Mac command-line tool `mots` (`swift run mots ../../data/mots.sqlite
  show ca enyorar`) shows the whole article.

## Phase 2 results (17 Dec 2026): built and checked on the simulator

- **App** (`App/`, XcodeGen `project.yml`, bundle id `com.martacodes.mots`, iOS 26): bundles `data/mots.sqlite`
  (app size about 235 MB), opened read-only from the bundle.
  - **Search screen:** a search field (autocapitalisation off) with results as you type, and an All / CA / IT /
    ES / EN filter. Each result shows a language badge with a short gloss or a form's grammar ("enyori →
    enyorar, 1st/3rd person singular present subjunctive"). With the field empty it shows favourites and recent
    words, which you can swipe to delete or clear. No results offers Glosbe.
  - **Word page:** headword, Wiktionary head line, IPA, "vaig: 1st person singular present indicative of anar",
    and "Also past participle of fare". Then translations by meaning, the first 6 with "Show all", where each
    word is a chip that opens its own page. Then other translations (Apertium / Italian Wiktionary, faded unless
    two sources agree), then definitions with examples. The toolbar has a favourite star and a Glosbe menu
    (to each other language, in an in-app Safari sheet).
  - **About:** sources and licences, and the date the dictionary was built.
- **Meaning order** (in MotsCore): more languages first, then meanings named in the first definitions of the
  word's entries (*anar* "to go" puts "go" before "head"; *fatto* puts "fact" before "high"). Exact search
  matches: the word as typed, then headwords before forms, then CA, IT, ES, EN.
- **Icon:** `tools/make-icon.swift`, a white card with a wine-red "M" and four dots in the language colours, on a
  red-to-orange gradient.
- **Checked on the simulator (iPhone 17)** with `-open ca:enyorar`, `-query enyor` launch arguments and
  screenshots: search, word pages (*enyorar*, *vaig* → *anar*, *fatto*), favourites and history, the
  not-found page. 16 MotsCore tests pass.
- **Not checked:** tapping (chips, Glosbe sheet, swipe to delete) wasn't driven on the simulator, and the app hasn't
  run on a real device. The first device build has to be started from Xcode (new bundle id).
