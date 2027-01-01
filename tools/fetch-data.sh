#!/bin/bash
# Downloads what tools/build_db.py reads into data/raw/ (about 880 MB): Wiktionary extracts from kaikki.org and
# Apertium's bilingual dictionaries. Files already there are kept: delete data/raw/ to get newer ones.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p data/raw/wikt data/raw/apertium

get() {  # get <file> <address>
    if [[ -s "$1" ]]; then echo "already there: $1"; return; fi
    echo "$1"
    curl -fL --retry 3 --progress-bar -o "$1.part" "$2"
    mv "$1.part" "$1"
}

for language in Catalan Italian Spanish French English; do
    name=$(echo "$language" | tr '[:upper:]' '[:lower:]')
    get "data/raw/wikt/en-$name.jsonl.gz" "https://kaikki.org/dictionary/$language/kaikki.org-dictionary-$language.jsonl.gz"
done
get data/raw/wikt/itwikt.jsonl.gz https://kaikki.org/itwiktionary/raw-wiktextract-data.jsonl.gz

for file in cat-ita.dix eng-cat.dix eng-ita.dix eng-spa.dix fra-cat.dix fra-eng.dix fra-ita.dix spa-ita.dix spa-cat.metadix; do
    pair=${file%%.*}
    get "data/raw/apertium/$file" "https://raw.githubusercontent.com/apertium/apertium-$pair/master/apertium-$pair.$file"
done
echo "Next: python3 -I tools/build_db.py data/raw data/mots.sqlite"
