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

## Phase 3: extras (started 17 Dec 2026)

Decisions:

1. **Favourites → Practica:** a "Send to Practica" screen. You pick the language you're learning (only
   favourites in that language) and the language of the meanings (it, en or es, which Practica supports). It
   makes one line per word, `enyorar	mancare / sentire la mancanza` (tab-separated; several translations joined
   with " / "), and hands it to the share sheet. "Add to Practica" then opens Practica's importer, where you choose
   the deck. Practica needs no changes, and Mots never writes into Practica's iCloud folder (on Practica's side
   only the Mac writes deck files). A .tsv file can be saved too.
2. **Catalan conjugation tables:** the first table of each Catalan verb on Wiktionary goes into a new
   `conjugation` table (JSON per verb). Shown on the verb's page: indicative (present, imperfect, preterite,
   future, conditional), subjunctive (present, imperfect), imperative, participles. The periphrastic past
   (*vaig parlar*) is built from *anar*. Italian and Spanish could follow the same way later (they would add
   about 20 MB).
3. **Look up in Mots, from anywhere:**
   - **Share extension "Look up in Mots":** select a word in any app and share it. A sheet shows the word's page
     inside the extension, read from the database in the app bundle, so there's no second copy.
   - **App Intent "Look up a word"** with an App Shortcut: works in Spotlight, Siri and Shortcuts, and opens Mots on
     the word.
   - **Spotlight:** favourites, recent words and your own words are indexed (Core Spotlight), and tapping one opens
     its page.
   - **Widget "Word of the day":** one of your favourites each day (or a common word while there are none), with
     its top translations. The app writes a small JSON snapshot to the App Group, as Practica does.
   - Needs an **App Group** (`group.com.martacodes.mots`) for the extension and widget to see favourites and your
     notes. The first device build after this phase has to be started from Xcode again.
4. **Your notes and corrections**, kept apart from the database so rebuilding it never loses them (a JSON file in
   the App Group):
   - **A note** on any word (free text).
   - **Your own translations** for a word, in any of the other languages. They show first, marked as yours.
   - **Hide a wrong translation** (*rammaricare*). "Show hidden" brings it back.
   - **Your own words:** a word the dictionary doesn't have (*tenir ganes*) becomes searchable, with your
     translations and note.

## Phase 3 results (17 Dec 2026): built and checked on the simulator

- **Conjugation:** 3,989 Catalan verbs (+3.5 MB, database now 245 MB). "Conjugation of anar" on the verb's
  page opens infinitive, gerund, participles, then each tense by person (jo, tu, ell/ella/vostè…), with the
  periphrastic past (*vaig anar*) after the simple past.
- **Your notes** (`Packages/MotsCore/.../UserNotes.swift`, saved as `notes.json` in the App Group): a "Yours"
  section at the top of the page (note and your translations, marked with a person icon). "Edit" or the ⋯
  menu opens the editor: note, add or delete translations per language, and bring back ones marked wrong.
  Touch and hold any translation to mark it wrong. The footer then offers "Show the N you marked wrong". Your
  own words show first in search ("tenir ganes"), and "No results" offers "Add … as your word".
- **Send to Practica:** "Send to Practica" in the Favourites header. Pick the language you're learning and
  the language of the meanings, check the list, then Share → Add to Practica. Format: a header row
  (`català<TAB>italiano`, which Practica skips) and one `word<TAB>a / b / c` line per word. Checked with Practica's
  own `CSVImport.parse`: header recognised, tab separator, nothing skipped, and a comma inside a translation is
  kept. The header also keeps a single word at two lines, so Practica's share extension sends it to the
  importer.
- **Look up in Mots** (share extension `com.martacodes.mots.lookup`): reads the app's database in place. One
  exact match opens its page directly; several (*casa* in CA/IT/ES) show a list.
- **"Look up a word" App Intent** with an App Shortcut ("Look up a word in Mots"): Spotlight, Siri and
  Shortcuts. With no language given, the best exact match decides.
- **Spotlight:** favourites, the last 100 words and your own words, with their top translations as the
  description. Tapping a result opens the word.
- **Widget "Word of the day"** (`com.martacodes.mots.widgets`; small, medium and Lock Screen): a favourite
  each day (a starter list of 30 Catalan words until there are favourites), with up to three translations in
  two languages. It reads `widget.json`, which the app writes after any change. Tapping opens the word
  (`mots://word/ca/enyorar`).
- **Checked on the simulator:** the conjugation table (*anar*), notes and hidden translations on *enyorar*,
  your word in search (*tenir*), the Send to Practica sheet (with and without favourites), and the widget
  snapshot contents (favourites, your translations first, hidden ones left out). 23 MotsCore tests pass.
- **Not checked:** the share extension, Siri/Spotlight and the widget on screen weren't driven (they need
  taps or system UI). Nothing has run on a device yet. The next device build must be started from Xcode: it
  registers the App Group and the two new extension ids.
- **Notes don't sync between devices** (local App Group). iCloud sync could come later, the Practica way.

## Phase 4: pronunciation and French (17 Dec 2026)

- **Pronunciation, the Practica way:** `Shared/Speech.swift` reads aloud with the system voice for each
  language (`AVSpeechSynthesizer`, nothing stored). Voices: ca-ES, it-IT, es-ES, fr-FR, en-GB. The simulator
  has all five (Catalan: Montse, Spanish: Mónica). Where: a speaker button by the headword, one per example
  sentence, one per conjugation row, and "Listen" in each translation's touch-and-hold menu. Better voices:
  Settings › Accessibility › Spoken Content › Voices on the phone.
- **French, a fifth language:** English Wiktionary's French entries (59 MB compressed download), French in
  the translation tables, and Apertium fra–cat, fra–ita and fra–eng. 98k French headwords; shared meanings
  went from 110k to 133k. **The database grows from 245 to 312 MB.** French pronominal verbs (*se souvenir*,
  *s'asseoir*) lead to the base verb. Colour: purple. Glosbe from French defaults to Italian. The widget and
  Spotlight show French words with Italian and Catalan. Practica export: French can be the language you're
  learning (meanings stay it/en/es, which is what Practica cards support).
- **Not done:** French conjugation tables (only Catalan has them). The same builder code would add them for
  about 5 MB.
- **Checked on the simulator:** *manquer* (FR) and *petó* (CA) pages, the voices on the simulator, and that
  *enyorar* now lists FR *languir, manquer, regretter*. 23 MotsCore tests pass. Not heard: the simulator
  screenshots can't play sound, so hearing the voices is left to you on the phone.

## Home screen polish (17 Dec 2026)

- **Language names never cut:** the one-line title "Català · italiano · español · français · English" was
  truncated on the phone. It's now five coloured chips (code and name) that wrap onto as many lines as they
  need. Tapping one searches in that language only (the search field says "Search in català"); tapping it
  again goes back to all five. Checked at the default text size and at Accessibility Medium.
- **Word of the day card** on the home screen: the widget's word, with its translations. Tapping it opens the
  word. It's chosen again whenever the app comes back on screen and at midnight (at first it only changed when
  the app was started afresh). Fewer than 30 favourites are topped up with starter words to a 30-day round, so
  one or two favourites don't come back every day.
- **Try:** six example words (CA *enyorar*, *tafaner*, *vaig*; IT *fatto*; ES *madrugar*; FR *manquer*)
  while the history is empty.
- **Your own words** have a person icon in search results.

## Phase 5: Catalan voices in four accents (28 Dec 2026)

- **Matxa, as in Practica:** Central, North-western, Valencian and Balearic, each with a woman's and a man's voice,
  made on the phone and offline. A tap on the speaker uses your accent (Central, woman, until you change it); touch
  and hold to hear any of the four, or to change the button's accent and voice. This covers the headword, the examples
  and the conjugation rows. "Listen" in a translation's touch-and-hold menu uses your accent.
- **`Packages/MotsVoices`:** espeak-ng 1.52.0 (C source, plus the data Catalan needs) turns text into phonemes, and
  ONNX Runtime 1.24.2 runs the model. The phonemes match Practica's on 407 words and sentences in all four accents.
- **Build:** run `tools/voices.sh` once. It puts the model (141 MB, not committed) in `data/voices/`, copied from
  Practica or downloaded. The app is now about 470 MB.
- **ONNX Runtime comes from a third party's copy:** Microsoft removed its Swift package, and its download server
  has a certificate that doesn't match. SwiftPM checks the file against the checksum recorded for Microsoft's own. The
  newer Mac build (1.31) contains telemetry; the iOS 1.24.2 one has no trace of it. Check before upgrading.
- **Loading:** 0.6 s instead of 5.6 s on the Mac, by skipping ONNX Runtime's memory planning (see `matxa.c`). It
  loads when a Catalan page opens, and is unloaded in the background or when memory runs low (about 300 MB in use).
- **The share extension keeps the iOS voice:** the model needs more memory than an extension gets.
- **Licences:** Matxa is CC BY-NC (non-commercial only) and espeak-ng is GPL 3, so this is for personal use.
- **Other languages:** Kokoro samples are in `build/voice-samples.html`, next to Apple's voices. To be decided.
- **Checked on the simulator:** all four accents play, a tap doesn't open the menu, and touch and hold does. It also
  compiles for a device. Not checked: how it sounds, and speed and memory on a real iPhone.
- **Single words were rushed (fixed the same day):** the model learnt from whole sentences and said a word on its own in
  0.2 to 0.3 s, so sounds disappeared (*lladre* → "lla"). Practica's code gives the same result for single words. Every
  text now goes between full stops, texts of up to three words are said at 1.35 times the length, and the extra silence
  is cut. Whisper recognised none of 20 single words before (Central, woman) and 14 to 17 after; Apple's Montse gets 15.
  Balearic is the hardest for it (5 to 11).
- **Accents side by side:** a Catalan word's page has a labelled button per chosen accent under the headword (Central and
  North-western to start with), instead of the single speaker. **Settings** (the gear on the home screen, where About now
  is too) chooses the accents, at least one, and the accent and voice of the other speaker buttons. Checked on the
  simulator with a UI test.

## Ready for everyday use (1 Jan 2027)

- **Your notes can't be lost by a bad read any more.** A notes file that couldn't be read used to count as "no notes", and
  the next change saved over it. A damaged file is now set aside (`notes-damaged-….json` in the App Group), nothing is
  saved over one that can't be read, and a failure shows an alert. Changes start from what is on disk, so the app and the
  share extension don't undo each other's.
- **Translations still being typed** in the notes editor are saved by Done. Only ones added with the plus button were.
- **"Add a translation" and "Add … as your word" opened Glosbe too:** two buttons in one list row are both pressed unless
  they have a style of their own.
- **Other apps' sound** comes back to its volume after a word is said.
- **Search** no longer shows "No results" for a moment while the first search is running.
- **Colours** of the languages are readable as small text in light and dark mode (contrast was as low as 2.4).
- **Project:** iPhone only, version numbers in one place, a privacy manifest, `tools/fetch-data.sh`, a README, and UI tests
  (`UITests/`).

## App icon (1 Jan 2027)

- A dictionary with a coloured thumb tab per language (`tools/make-icon.swift`). It replaces the flower, which looked too
  much like Apple's Photos.
- The code is under the GPL 3 (`LICENSE`), as espeak-ng's is.

## First app icon (28 Dec 2026)

- A flower with a petal per language, in the app's colours, on cream (`tools/make-icon.swift`). It replaces the "M" card,
  which had only four of the five languages.
