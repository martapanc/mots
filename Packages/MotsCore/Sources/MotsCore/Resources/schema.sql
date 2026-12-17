-- Mots dictionary database. Built on the Mac by tools/build_db.py; read by MotsCore in the app.
-- Languages are ISO codes: ca, it, es, en. `fold` is the search key: lower case, accents and the Catalan
-- middle dot removed (Folding.swift and fold() in build_db.py must agree).

CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);

-- A dictionary entry: one word, one part of speech, in one language (from Wiktionary).
CREATE TABLE entry (
    id INTEGER PRIMARY KEY,
    lang TEXT NOT NULL,
    word TEXT NOT NULL,
    pos TEXT NOT NULL,          -- noun, verb, adj, adv, phrase…
    head TEXT,                  -- headline as Wiktionary prints it: "casa f (plural cases)"
    ipa TEXT,
    senses TEXT NOT NULL        -- JSON: [{"g": gloss, "t": [tags], "x": [[example, english]]}]
);
CREATE INDEX entry_word ON entry (lang, word);

-- A meaning shared by the four languages: one row of an English Wiktionary translation table.
CREATE TABLE meaning (
    id INTEGER PRIMARY KEY,
    en TEXT NOT NULL,           -- the English headword ("miss")
    pos TEXT NOT NULL,
    gloss TEXT NOT NULL         -- "to feel the absence of"
);

-- The words that express a meaning, in each language (English included: the headword itself).
CREATE TABLE meaning_word (
    meaning_id INTEGER NOT NULL REFERENCES meaning (id),
    lang TEXT NOT NULL,
    word TEXT NOT NULL,
    note TEXT                   -- "f", "Valencia", "colloquial"…
);
CREATE INDEX meaning_word_word ON meaning_word (lang, word);
CREATE INDEX meaning_word_meaning ON meaning_word (meaning_id);

-- Plain word pairs with no meaning attached (Apertium, Italian Wiktionary). Stored once per pair, a < b by lang.
CREATE TABLE pair (
    lang_a TEXT NOT NULL, word_a TEXT NOT NULL,
    lang_b TEXT NOT NULL, word_b TEXT NOT NULL,
    source TEXT NOT NULL        -- apertium, itwikt
);
CREATE INDEX pair_a ON pair (lang_a, word_a);
CREATE INDEX pair_b ON pair (lang_b, word_b);

-- Verb conjugation tables (Catalan for now), one JSON object per verb:
-- {"inf": "anar", "ger": "anant", "pp": ["anat", "anada", "anats", "anades"],
--  "ind.pres": [["vaig"], ["vas"], ["va"], ["anem"], ["aneu"], ["van"]], …}
-- Tenses: ind.pres ind.impf ind.pret ind.fut ind.cond subj.pres subj.impf imp. Six persons: 1sg 2sg 3sg 1pl 2pl 3pl
-- (imperative: 2sg, formal 3sg, 1pl, 2pl, formal 3pl). Each slot is a list: some have variants.
CREATE TABLE conjugation (lang TEXT NOT NULL, word TEXT NOT NULL, tables TEXT NOT NULL, PRIMARY KEY (lang, word));

-- Everything you can search for: headwords, words that only appear in translations, and inflected forms.
CREATE TABLE headword (
    fold TEXT NOT NULL,
    lang TEXT NOT NULL,
    word TEXT NOT NULL,
    lemma TEXT NOT NULL,        -- for an inflected form, the word it belongs to; '' for a headword
    note TEXT,                  -- form: abbreviated, "1sg pres ind"; headword: first short gloss
    rank INTEGER NOT NULL,      -- how much the dictionary has on it (meanings + pairs); orders results
    PRIMARY KEY (fold, lang, word, lemma)
) WITHOUT ROWID;                -- stored sorted by `fold`: prefix search needs no separate index
