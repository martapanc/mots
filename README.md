<img src="docs/icon.png" width="96" alt="Mots icon: a dictionary with five coloured tabs">

# Mots

An offline dictionary for iPhone in five languages: Catalan, Italian, Spanish, French and English. Look a word up in any of
them and see its translations into the others on one page, grouped by meaning.

| Home | A word's page |
| --- | --- |
| <img src="docs/home.png" width="260" alt="Home screen with the language chips and the word of the day"> | <img src="docs/word.png" width="260" alt="The page for enyorar, with translations by meaning"> |

## What it does

- **Search as you type**, ignoring accents and case. Inflected forms lead to their word (*vaig* → *anar*, *fatto* → *fare*).
- **Translations by meaning**, then definitions, examples and, for about 4,000 Catalan verbs, conjugation tables.
- **Catalan read aloud in four accents** (Central, North-western, Valencian, Balearic), made on the phone. The other
  languages use the iOS voices.
- **Your own notes, translations and words**, kept apart from the dictionary. Wrong translations can be hidden.
- **Around iOS:** a "Look up in Mots" share extension, a word of the day widget, Spotlight, Siri and Shortcuts.
- **Favourites**, which can be sent to Practica, a flashcard app, as a word list.

The dictionary, the Catalan voices and your notes all work offline. Mots collects nothing. Only the Glosbe buttons open a
website.

## Build it

You need a Mac with Xcode 27 (the app runs on iOS 26 or later), [XcodeGen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`) and Python 3.

The dictionary (312 MB) and the voice model (141 MB) aren't in the repository. Make them once, then generate the project:

```sh
tools/fetch-data.sh                                     # about 880 MB, into data/raw/
python3 -I tools/build_db.py data/raw data/mots.sqlite  # a minute or two
tools/voices.sh                                         # the Catalan voices, into data/voices/
xcodegen                                                # writes Mots.xcodeproj
open Mots.xcodeproj
```

Run `xcodegen` again after adding a file or changing `project.yml`. To run Mots on your own iPhone, change
`DEVELOPMENT_TEAM`, the `com.martacodes` bundle ids and the App Group: they are in `project.yml`, and the App Group is also
in `Shared/SharedStore.swift`.

## Test it

```sh
(cd Packages/MotsCore && swift test)     # search, articles, notes: under a second
(cd Packages/MotsVoices && swift test)   # the voices: needs tools/voices.sh
xcodebuild test -project Mots.xcodeproj -scheme Mots -derivedDataPath build \
  -destination 'platform=iOS Simulator,name=iPhone 17'   # the app itself
```

The UI tests add a made-up word to the simulator's notes each time. To check the database from the terminal:

```sh
cd Packages/MotsCore
swift run mots ../../data/mots.sqlite show ca enyorar
swift run mots ../../data/mots.sqlite search fatto it
```

## Where things are

| Folder | What's in it |
| --- | --- |
| `App/` | The app: home and search, settings, Spotlight and Siri |
| `Shared/` | What the app and the share extension both use: the word's page, notes, speech, storage |
| `ShareExtension/`, `Widgets/` | "Look up in Mots" and the word of the day |
| `Packages/MotsCore` | The dictionary, your notes and the word of the day's choice. No UI |
| `Packages/MotsVoices` | The Catalan voices: espeak-ng for the sounds, ONNX Runtime for the Matxa model |
| `UITests/` | Tests that tap through the app |
| `tools/` | Downloads, the database builder, the icon |

`PLAN.md` has the decisions behind all this, phase by phase.

Your notes are in `notes.json` in the App Group, never in the database, so a new dictionary doesn't touch them. If that file
is ever damaged, Mots keeps it as `notes-damaged-….json` and starts a new one.

## Release it

1. Raise `CURRENT_PROJECT_VERSION` in `project.yml` (and `MARKETING_VERSION` for a new version), then run `xcodegen`.
2. Run the tests.
3. In Xcode: Product › Archive, then Distribute App › Release Testing. The iPhones must be registered in the developer
   account.

## Licences

Mots's own code is under the [GNU GPL 3](LICENSE), © 2026–2027 Marta Pancaldi. The licence covers the code, not the data and
voices the app is built with, which keep their own terms:

| What | Licence |
| --- | --- |
| [Wiktionary](https://www.wiktionary.org), extracted by [kaikki.org](https://kaikki.org) | CC BY-SA 4.0 |
| [Apertium](https://www.apertium.org) word lists | GPL |
| [Matxa](https://huggingface.co/projecte-aina/matxa-tts-cat-multiaccent) voices, by Projecte Aina | CC BY-NC 4.0: **non-commercial use only** |
| [eSpeak NG](https://github.com/espeak-ng/espeak-ng), in `Packages/MotsVoices/Sources/CEspeak` | GPL 3 |
| [ONNX Runtime](https://onnxruntime.ai) | MIT |

The word data and the voice model aren't in this repository. A built app with the voices in it is for personal,
non-commercial use.
