"""Phase 0: how well do open sources cover Catalan -> Italian / Spanish / English?

Run from the repo root:  python3 -I tools/phase0.py data/raw tools/testwords.txt
Prints coverage per source and writes data/phase0-report.tsv with every word's translations.
"""
import collections
import gzip
import json
import re
import sys
import unicodedata
from pathlib import Path

RAW = Path(sys.argv[1])
WORDS = Path(sys.argv[2])
REPORT = RAW.parent / "phase0-report.tsv"

# pairs[target_lang][catalan_lemma] -> {translation: set(sources)}
pairs = {t: collections.defaultdict(lambda: collections.defaultdict(set)) for t in ("it", "es", "en")}


def norm(s):
    return unicodedata.normalize("NFC", s.strip().lower())


# --- Apertium -----------------------------------------------------------------
ENTRY = re.compile(r"<e\b[^>]*>(.*?)</e>", re.S)
SIDE = re.compile(r"<(l|r)>(.*?)</\1>", re.S)


def lemma(xml):
    xml = xml.replace("<b/>", " ")
    xml = re.sub(r"<s [^>]*/>", "", xml)
    return re.sub(r"<[^>]+>", "", xml).strip()


def apertium(path, left, right):
    """Yield (left_lemma, right_lemma) from a bilingual .dix, skipping comments and identity entries."""
    text = re.sub(r"<!--.*?-->", "", path.read_text(encoding="utf-8"), flags=re.S)
    for m in ENTRY.finditer(text):
        sides = dict(SIDE.findall(m.group(1)))
        if "l" in sides and "r" in sides:
            a, b = lemma(sides["l"]), lemma(sides["r"])
            if a and b and not a.startswith("_"):
                yield norm(a), norm(b)


ap = RAW / "apertium"
for ca, it in apertium(ap / "cat-ita.dix", "ca", "it"):
    pairs["it"][ca][it].add("apertium")
for es, ca in apertium(ap / "spa-cat.metadix", "es", "ca"):
    pairs["es"][ca][es].add("apertium")
eng_cat = collections.defaultdict(set)
for en, ca in apertium(ap / "eng-cat.dix", "en", "ca"):
    pairs["en"][ca][en].add("apertium")
    eng_cat[ca].add(en)
eng_ita = collections.defaultdict(set)
for en, it in apertium(ap / "eng-ita.dix", "en", "it"):
    eng_ita[en].add(it)

# --- English Wiktionary, Catalan entries: English glosses + inflected forms ---
form_to_lemma = collections.defaultdict(set)
catalan_headwords = set()
with gzip.open(RAW / "wikt/en-catalan.jsonl.gz", "rt", encoding="utf-8") as f:
    for line in f:
        d = json.loads(line)
        w = norm(d["word"])
        catalan_headwords.add(w)
        for form in d.get("forms", []):
            if form.get("source") == "conjugation" or "canonical" not in form.get("tags", []):
                fw = norm(form["form"])
                if fw and " " not in fw and fw != w:
                    form_to_lemma[fw].add(w)
        for s in d.get("senses", []):
            if "form-of" in s.get("tags", []):
                for fo in s.get("form_of", []):
                    form_to_lemma[w].add(norm(fo["word"]))
                continue
            for g in s.get("glosses", [])[:1]:
                # Short glosses ("house, home") are usable translations; long ones are definitions.
                for part in re.split(r"[;,]", re.sub(r"\(.*?\)", "", g)):
                    part = norm(part)
                    if part and len(part.split()) <= 3:
                        pairs["en"][w][part].add("en-wiktionary")

# --- Italian Wiktionary: Italian entries whose translation tables list Catalan -
with gzip.open(RAW / "wikt/itwikt.jsonl.gz", "rt", encoding="utf-8") as f:
    for line in f:
        if '"lang_code": "ca"' not in line:
            continue
        d = json.loads(line)
        if d.get("lang_code") != "it":
            continue
        for t in d.get("translations", []):
            if t.get("lang_code") == "ca" and t.get("word"):
                pairs["it"][norm(t["word"])][norm(d["word"])].add("it-wiktionary")

# --- English Wiktionary translation tables: words grouped by English meaning --
# One table row = (English word, part of speech, meaning) with its ca / it / es words side by side.
meanings = collections.Counter()
with gzip.open(RAW / "wikt/en-english.jsonl.gz", "rt", encoding="utf-8") as f:
    for line in f:
        if '"lang_code": "ca"' not in line:
            continue
        d = json.loads(line)
        trs = list(d.get("translations", []))
        for s in d.get("senses", []):
            trs += s.get("translations", [])
        groups = collections.defaultdict(lambda: collections.defaultdict(set))
        for t in trs:
            if t.get("lang_code") in ("ca", "it", "es") and t.get("word"):
                groups[t.get("sense", "")][t["lang_code"]].add(norm(t["word"]))
        en = norm(d["word"])
        for sense, by in groups.items():
            for ca in by.get("ca", ()):
                meanings[ca] += 1
                pairs["en"][ca][en].add("en-wikt-table")
                for target in ("it", "es"):
                    for w in by.get(target, ()):
                        pairs[target][ca][w].add("en-wikt-table")

# --- Evaluate -----------------------------------------------------------------
words = []
for line in WORDS.read_text(encoding="utf-8").splitlines():
    line = line.split("#")[0].strip()
    if line:
        tag, w = line.split("\t") if "\t" in line else ("common", line)
        words.append((tag, norm(w)))


PRONOMINAL = re.compile(r"(-se'n|-se|'s|-'n|-ne)$")


def lookup(target, w):
    if w in pairs[target]:
        return pairs[target][w], w
    base = PRONOMINAL.sub("", w)
    if base != w and base in pairs[target]:
        return pairs[target][base], base
    for lem in sorted(form_to_lemma.get(w, ())):  # inflected form -> lemma
        if lem in pairs[target]:
            return pairs[target][lem], lem
    return {}, None


stats = collections.Counter()
with REPORT.open("w", encoding="utf-8") as out:
    out.write("group\tword\tlemma\tlang\ttranslations (sources)\n")
    for tag, w in words:
        stats[(tag, "total")] += 1
        for target in ("it", "es", "en"):
            found, lem = lookup(target, w)
            if found:
                stats[(tag, target)] += 1
                srcs = set().union(*found.values())
                for s in srcs:
                    stats[(tag, target, s)] += 1
                # "by meaning" = from a Wiktionary table, not only Apertium's word list.
                if srcs - {"apertium"}:
                    stats[(tag, target, "by-meaning")] += 1
            shown = "; ".join(f"{t} ({','.join(sorted(s))})" for t, s in sorted(found.items())[:12])
            out.write(f"{tag}\t{w}\t{lem or ''}\t{target}\t{shown}\n")

print(f"Catalan headwords in en-wiktionary: {len(catalan_headwords):,}; inflected forms indexed: {len(form_to_lemma):,}")
for t in ("it", "es", "en"):
    print(f"Catalan lemmas with a {t} translation: {len(pairs[t]):,}")
for tag in sorted({k[0] for k in stats}):
    n = stats[(tag, "total")]
    print(f"\n[{tag}] {n} words")
    for t in ("it", "es", "en"):
        srcs = sorted({k[2] for k in stats if k[0] == tag and k[1] == t and len(k) == 3})
        detail = ", ".join(f"{s} {stats[(tag, t, s)]}" for s in srcs)
        print(f"  -> {t}: {stats[(tag, t)]}/{n} ({100 * stats[(tag, t)] // max(n, 1)}%)  [{detail}]")
print(f"\nReport: {REPORT}")
