"""Build the Mots dictionary database from Wiktionary (kaikki.org) and Apertium.

Run from the repo root:
    python3 -I tools/build_db.py data/raw data/mots.sqlite

Inputs (see PLAN.md): data/raw/wikt/en-{catalan,italian,spanish,french,english}.jsonl.gz, itwikt.jsonl.gz,
data/raw/apertium/*.dix. Takes a few minutes, mostly reading the English extract.
"""
import collections
import gzip
import json
import re
import sqlite3
import sys
import time
import unicodedata
from pathlib import Path

RAW = Path(sys.argv[1])
OUT = Path(sys.argv[2])
SCHEMA = Path(__file__).resolve().parent.parent / "Packages/MotsCore/Sources/MotsCore/Resources/schema.sql"
LANGS = ("ca", "it", "es", "fr", "en")
FOREIGN = ("ca", "it", "es", "fr")  # languages whose words appear in English translation tables
T0 = time.time()


def log(msg):
    print(f"[{time.time() - T0:6.1f}s] {msg}", flush=True)


def fold(s):
    """Search key. Must match Folding.swift: lower case, compatibility-decomposed, combining marks dropped."""
    s = s.replace("·", "").replace("’", "'").lower()
    s = unicodedata.normalize("NFKD", s)
    return "".join(c for c in s if not unicodedata.combining(c)).strip()


def clean(s):
    return unicodedata.normalize("NFC", " ".join(s.split()))


def short(s, n):
    return s if len(s) <= n else s[: n - 1].rstrip() + "…"


# Tags worth showing next to a translation.
GENDER = {"masculine": "m", "feminine": "f", "neuter": "n", "plural": "pl"}
SHOWN_TAGS = {
    "colloquial", "informal", "formal", "vulgar", "slang", "dated", "archaic", "rare", "literary",
    "figuratively", "regional", "Valencia", "Valencian", "Balearic", "Central", "North-Western",
    "Northern", "Spain", "Latin-America", "Mexico", "Argentina", "Rioplatense", "UK", "US", "Tuscany",
    "Southern-Italy", "Northern-Italy", "Sicily", "France", "Quebec", "Belgium", "Switzerland",
}

db_path = OUT.with_suffix(".tmp")
db_path.unlink(missing_ok=True)
db = sqlite3.connect(db_path)
db.executescript("PRAGMA journal_mode=OFF; PRAGMA synchronous=OFF;")
db.executescript(SCHEMA.read_text())

forms = []  # (lang, form, lemma, note)
entry_words = collections.defaultdict(set)  # lang -> {word}
first_gloss = {}  # (lang, word) -> (number of senses, short gloss of the entry with the most senses)
REGIONS = {"Valencia", "Valencian", "Balearic", "Central", "North-Western", "Northern"}


# Form notes are stored abbreviated ("1sg pres ind"); FormNote.swift spells them out.
ABBREV = [
    ("first/third-person", "1/3"), ("first-person", "1"), ("second-person", "2"), ("third-person", "3"),
    (" singular", "sg"), (" plural", "pl"), ("singular", "sg"), ("plural", "pl"), ("present", "pres"),
    ("indicative", "ind"), ("subjunctive", "subj"), ("imperfect", "impf"), ("preterite", "pret"),
    ("imperative", "imp"), ("conditional", "cond"), ("future", "fut"), ("past historic", "pasthist"),
    ("past participle", "pp"), ("participle", "ptcp"), ("gerund", "ger"), ("infinitive", "inf"),
    ("masculine", "m"), ("feminine", "f"),
]


TAG_ORDER = [
    "first-person", "second-person", "third-person", "masculine", "feminine", "singular", "plural", "present",
    "imperfect", "preterite", "future", "conditional", "indicative", "subjunctive", "imperative", "participle",
    "gerund", "infinitive",
]


def form_note(gloss, tags=()):
    """'first-person singular present indicative of soterrar' -> '1sg pres ind'; None to skip the form."""
    if "combined with" in gloss:  # Spanish clitic forms (dámelo): millions of rows, little use.
        return None
    note = re.sub(r"\s+of\s+.*$", "", gloss).strip()
    if note.startswith("inflection"):  # "inflection of enyorar:": the grammar is in the tags
        tags = set(tags)
        if {"first-person", "third-person"} <= tags:
            tags = (tags - {"first-person", "third-person"}) | {"first/third-person"}
        note = " ".join(t for t in ["first/third-person"] + TAG_ORDER if t in tags) or note
    for long, abbr in ABBREV:
        note = note.replace(long, abbr)
    return short(note, 40)


TENSES = [
    ("ind.pres", {"indicative", "present"}), ("ind.impf", {"indicative", "imperfect"}),
    ("ind.pret", {"indicative", "preterite"}), ("ind.fut", {"indicative", "future"}),
    ("ind.cond", {"conditional"}), ("subj.pres", {"subjunctive", "present"}),
    ("subj.impf", {"subjunctive", "imperfect"}), ("imp", {"imperative"}),
]
conjugations = {}  # (lang, word) -> tables


def conjugation(d):
    """The verb's first conjugation table (Wiktionary may add a second, e.g. anar as an auxiliary)."""
    tables, seen_table = {}, 0
    for f in d.get("forms", []):
        if f.get("source") != "conjugation":
            continue
        tags = set(f.get("tags", []))
        if "table-tags" in tags:
            seen_table += 1
            if seen_table > 1:
                break
            continue
        form = clean(f.get("form", ""))
        if not form or form == "-" or "negative" in tags or "inflection-template" in tags:
            continue
        if "infinitive" in tags:
            tables.setdefault("inf", form)
        elif "gerund" in tags:
            tables.setdefault("ger", form)
        elif "participle" in tags and "past" in tags:
            slot = (0 if "masculine" in tags else 1) + (2 if "plural" in tags else 0)
            pp = tables.setdefault("pp", ["", "", "", ""])
            pp[slot] = pp[slot] or form
        else:
            key = next((k for k, need in TENSES if need <= tags), None)
            if key is None:
                continue
            if "first-person" in tags:
                person = 0
            elif "second-person" in tags:
                person = 1
            elif "third-person" in tags or "second-person-semantically" in tags:
                person = 2
            else:
                continue
            slot = person + (3 if "plural" in tags else 0)
            row = tables.setdefault(key, [[] for _ in range(6)])
            if form not in row[slot]:
                row[slot].append(form)
    return tables if any(k.startswith("ind.") for k in tables) else None


def add_entry(lang, d, keep_entry=True):
    """Store a Wiktionary entry; its form-of senses become searchable forms instead."""
    word = clean(d["word"])
    senses = []
    for s in d.get("senses", []):
        if s.get("form_of"):
            note = form_note(clean((s.get("glosses") or [""])[0]), s.get("tags", []))
            for fo in s["form_of"]:
                if fo.get("word") and note is not None:
                    forms.append((lang, word, clean(fo["word"]), note))
            continue
        if not keep_entry:
            continue
        glosses = s.get("raw_glosses") or s.get("glosses")
        if not glosses:
            continue
        sense = {"g": clean(glosses[-1])}
        tags = [t for t in s.get("tags", []) if t in SHOWN_TAGS]
        if sum(t in REGIONS for t in tags) > 2:  # a list of accents from the pronunciation, not a usage label
            tags = [t for t in tags if t not in REGIONS]
        if tags:
            sense["t"] = tags
        ex = [
            [short(clean(e["text"]), 220), short(clean(e.get("english") or e.get("translation") or ""), 220)]
            for e in s.get("examples", [])
            if e.get("text") and lang != "en"  # English examples: skipped, they add 30 MB
        ][:2]
        if ex:
            sense["x"] = ex
        senses.append(sense)
    if not senses:
        return
    senses = senses[:10]
    if lang == "ca" and d.get("pos") == "verb" and (lang, word) not in conjugations:
        tables = conjugation(d)
        if tables:
            conjugations[(lang, word)] = tables
    head = (d.get("head_templates") or [{}])[0].get("expansion")
    ipa = next((x["ipa"] for x in d.get("sounds", []) if x.get("ipa")), None)
    db.execute(
        "INSERT INTO entry (lang, word, pos, head, ipa, senses) VALUES (?,?,?,?,?,?)",
        (lang, word, d.get("pos", ""), head, ipa, json.dumps(senses, ensure_ascii=False, separators=(",", ":"))),
    )
    entry_words[lang].add(word)
    gloss = short(re.sub(r"^\(.*?\)\s*", "", senses[0]["g"]), 60)
    if len(senses) > first_gloss.get((lang, word), (0, ""))[0]:
        first_gloss[(lang, word)] = (len(senses), gloss)


# --- Catalan, Italian and Spanish entries -------------------------------------
for lang, name in (("ca", "catalan"), ("it", "italian"), ("es", "spanish"), ("fr", "french")):
    with gzip.open(RAW / f"wikt/en-{name}.jsonl.gz", "rt", encoding="utf-8") as f:
        for line in f:
            add_entry(lang, json.loads(line))
    log(f"{lang}: {len(entry_words[lang]):,} headwords")

# --- English entries and the translation tables (meanings) --------------------
PAREN = re.compile(r"\s*\(([^)]*)\)\s*")


def translation_word(t):
    """Clean one translation: returns (word, note) or None."""
    word = clean(t.get("word", ""))
    notes = PAREN.findall(word)
    word = PAREN.sub(" ", word).strip()
    if not word or word.startswith("-") or word.endswith("-") or len(word) > 60:
        return None
    tags = t.get("tags", [])
    notes = [GENDER[g] for g in tags if g in GENDER] + [g for g in tags if g in SHOWN_TAGS] + notes
    if t.get("english"):
        notes.append(clean(t["english"]))
    return word, ", ".join(dict.fromkeys(notes)) or None


meaning_id = 0
WANTED = tuple(f'"lang_code": "{l}"' for l in FOREIGN)
with gzip.open(RAW / "wikt/en-english.jsonl.gz", "rt", encoding="utf-8") as f:
    for line in f:
        has_tr = any(w in line for w in WANTED)
        if not has_tr and '"form_of"' not in line:
            continue
        d = json.loads(line)
        if d.get("lang_code") != "en":
            continue
        en = clean(d["word"])
        if has_tr:
            trs = list(d.get("translations", []))
            for s in d.get("senses", []):
                trs += s.get("translations", [])
            groups = collections.defaultdict(lambda: collections.defaultdict(dict))
            for t in trs:
                if t.get("lang_code") in FOREIGN:
                    w = translation_word(t)
                    if w:
                        groups[clean(t.get("sense") or "")][t["lang_code"]].setdefault(w[0], w[1])
            for gloss, by in groups.items():
                meaning_id += 1
                gloss = re.sub(r"\s*—\s*see also .*$", "", gloss)
                db.execute("INSERT INTO meaning VALUES (?,?,?,?)", (meaning_id, en, d.get("pos", ""), gloss))
                rows = [(meaning_id, "en", en, None)]
                rows += [(meaning_id, l, w, n) for l, ws in by.items() for w, n in ws.items()]
                db.executemany("INSERT INTO meaning_word VALUES (?,?,?,?)", rows)
        add_entry("en", d, keep_entry=has_tr)  # other English words: only their forms
log(f"en: {len(entry_words['en']):,} headwords; {meaning_id:,} meanings")

# --- Word pairs: Apertium and Italian Wiktionary ------------------------------
pairs = set()


def add_pair(la, a, lb, b, source):
    a, b = clean(a), clean(b)
    if not a or not b or re.search(r"[\d_<>]", a + b):
        return
    if la > lb:
        la, a, lb, b = lb, b, la, a
    pairs.add((la, a, lb, b, source))


ENTRY = re.compile(r"<e\b[^>]*>(.*?)</e>", re.S)
SIDE = re.compile(r"<(l|r)>(.*?)</\1>", re.S)


def dix_lemma(xml):
    xml = xml.replace("<b/>", " ")
    return re.sub(r"<[^>]+>", "", re.sub(r"<s [^>]*/>", "", xml)).strip()


for name, left, right in (
    ("cat-ita.dix", "ca", "it"), ("spa-cat.metadix", "es", "ca"), ("eng-cat.dix", "en", "ca"),
    ("eng-ita.dix", "en", "it"), ("spa-ita.dix", "es", "it"), ("eng-spa.dix", "en", "es"),
    ("fra-cat.dix", "fr", "ca"), ("fra-ita.dix", "fr", "it"), ("fra-eng.dix", "fr", "en"),
):
    text = re.sub(r"<!--.*?-->", "", (RAW / "apertium" / name).read_text(encoding="utf-8"), flags=re.S)
    for m in ENTRY.finditer(text):
        sides = dict(SIDE.findall(m.group(1)))
        if "l" in sides and "r" in sides:
            a, b = dix_lemma(sides["l"]), dix_lemma(sides["r"])
            if not a.startswith("_"):
                add_pair(left, a, right, b, "apertium")
log(f"apertium: {len(pairs):,} pairs")

with gzip.open(RAW / "wikt/itwikt.jsonl.gz", "rt", encoding="utf-8") as f:
    for line in f:
        if not any(f'"lang_code": "{l}"' in line for l in ("ca", "es", "fr", "en")):
            continue
        d = json.loads(line)
        if d.get("lang_code") != "it":
            continue
        for t in d.get("translations", []):
            if t.get("lang_code") in ("ca", "es", "fr", "en"):
                w = translation_word(t)
                if w:
                    add_pair("it", d["word"], t["lang_code"], w[0], "itwikt")
db.executemany("INSERT INTO pair VALUES (?,?,?,?,?)", sorted(pairs))
log(f"pairs with Italian Wiktionary: {len(pairs):,}")

# --- Search index -------------------------------------------------------------
rank = collections.Counter()
for lang, word, n in db.execute("SELECT lang, word, count(*) FROM meaning_word GROUP BY lang, word"):
    rank[(lang, word)] += 3 * n
for la, a, lb, b, _ in pairs:
    rank[(la, a)] += 1
    rank[(lb, b)] += 1
known = set(rank)
for lang, words in entry_words.items():
    for w in words:
        rank[(lang, w)] += 5
        known.add((lang, w))

rows = [(fold(w), l, w, "", first_gloss.get((l, w), (0, None))[1], rank[(l, w)]) for l, w in known]
seen = set()
for lang, form, lemma, note in forms:
    # Keep forms of words the dictionary knows; English forms only for words with translations.
    if (lang, lemma) in known and (lang, form, lemma) not in seen and form != lemma:
        seen.add((lang, form, lemma))
        rows.append((fold(form), lang, form, lemma, note, 0))
db.executemany("INSERT OR IGNORE INTO headword VALUES (?,?,?,?,?,?)", sorted(rows))
log(f"headwords: {len(known):,}; forms: {len(seen):,}")

db.executemany(
    "INSERT INTO conjugation VALUES (?,?,?)",
    [(l, w, json.dumps(t, ensure_ascii=False, separators=(",", ":"))) for (l, w), t in conjugations.items()],
)
log(f"conjugation tables: {len(conjugations):,}")
db.executemany(
    "INSERT INTO meta VALUES (?,?)",
    [
        ("built", time.strftime("%Y-%m-%d")),
        ("sources", "Wiktionary via kaikki.org (CC BY-SA 4.0); Apertium bilingual dictionaries (GPL)"),
    ],
)
db.commit()
db.execute("ANALYZE")
db.execute("VACUUM")
db.close()
db_path.replace(OUT)
log(f"wrote {OUT} ({OUT.stat().st_size / 1e6:.0f} MB)")
