import Foundation

/// The dictionary: search as you type, and the full page for a word. Reads the SQLite file built by
/// tools/build_db.py (schema in Resources/schema.sql). Safe to share between tasks: queries run one at a time.
public final class MotsDictionary: @unchecked Sendable {
    private let db: SQLiteConnection
    private let lock = NSLock()

    /// Opens a dictionary database read-only.
    public init(path: String) throws {
        db = try SQLiteConnection(path: path)
    }

    /// Creates an empty database with the dictionary's schema (tests and tools).
    public static func create(at path: String) throws -> SQLiteBuilder {
        let connection = try SQLiteConnection(path: path, readOnly: false)
        let schema = try String(contentsOf: Bundle.module.url(forResource: "schema", withExtension: "sql")!, encoding: .utf8)
        try connection.execute(schema)
        return SQLiteBuilder(connection: connection)
    }

    private func locked<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }

    // MARK: Search

    /// Words starting with `query` (accents, case and the middle dot ignored), best first: exact matches, the
    /// word as typed before its variants (casa before Casà), headwords before inflected forms, exact matches in
    /// the order of `preferred` languages; then the words the dictionary knows most about.
    public func search(
        _ query: String, in language: Language? = nil, preferred: [Language] = Language.allCases, limit: Int = 40
    ) throws -> [SearchHit] {
        let key = fold(query)
        guard !key.isEmpty else { return [] }
        // Everything starting with `key` sorts between `key` and `key` + the highest code point.
        var sql = """
            SELECT lang, word, lemma, note FROM headword
            WHERE fold >= ?1 AND fold < ?1 || char(1114111)
            """
        let typed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let parameters: [any SQLiteValue] = [key, limit, language?.code ?? "", typed]
        if language != nil { sql += " AND lang = ?3" }
        // Short prefixes match a large share of the dictionary: skip forms there, they're found once typed out.
        if key.count < 3 { sql += " AND (lemma = '' OR fold = ?1)" }
        let order = preferred.enumerated().map { "WHEN '\($0.element.code)' THEN \($0.offset)" }.joined(separator: " ")
        sql += """
             ORDER BY fold = ?1 DESC, word = ?4 DESC, lemma = '' DESC,
            CASE WHEN fold = ?1 THEN CASE lang \(order) ELSE 9 END END, rank DESC, length(fold) LIMIT ?2
            """
        return try locked {
            try db.query(sql, parameters) { row in
                let lemma = row.string(2) ?? ""
                return SearchHit(
                    language: Language(rawValue: row.string(0)!)!,
                    word: row.string(1)!,
                    lemma: lemma.isEmpty ? nil : lemma,
                    note: row.string(3).map { lemma.isEmpty ? $0 : expandFormNote($0) }
                )
            }
        }
    }

    // MARK: Articles

    /// The page for `word`. If the dictionary has nothing under that exact word, follows it to its base
    /// word: an inflected form (vaig → anar) or a pronominal verb (fer-se → fer).
    public func article(for word: String, in language: Language) throws -> Article {
        var direct = try exactArticle(for: word, in: language)
        let bases = try baseWords(for: word, in: language).filter { $0.0 != word }
        // Word-list pairs alone are weak: a form of a real entry is a better page (cases → casa).
        if direct.entries.isEmpty && direct.meanings.isEmpty {
            for (base, note) in bases {
                var article = try exactArticle(for: base, in: language)
                if !article.entries.isEmpty || !article.meanings.isEmpty {
                    article.arrivedFrom = Redirect(word: word, note: note)
                    return article
                }
            }
        }
        // fatto is an adjective, and also the past participle of fare.
        direct.alsoFormOf = bases.filter { $0.1 != "pronominal" }.map { Redirect(word: $0.0, note: $0.1) }
        return direct
    }

    private func exactArticle(for word: String, in language: Language) throws -> Article {
        try locked {
            let entries = try db.query(
                "SELECT id, word, pos, head, ipa, senses FROM entry WHERE lang = ?1 AND word = ?2 ORDER BY id",
                [language.code, word]
            ) { row in
                Entry(
                    id: row.int(0), word: row.string(1)!, partOfSpeech: row.string(2)!,
                    head: row.string(3), ipa: row.string(4),
                    senses: (try? JSONDecoder().decode([Sense].self, from: Data(row.string(5)!.utf8))) ?? []
                )
            }
            let meanings = try self.meanings(for: word, in: language, glosses: entries.flatMap { $0.senses.prefix(2).map(\.gloss) })
            let shown = Dictionary(grouping: meanings.flatMap { m in m.words.flatMap { lang, terms in terms.map { (lang, $0.word) } } }) { $0.0 }
                .mapValues { Set($0.map(\.1)) }
            var other: [Language: [OtherTranslation]] = [:]
            let pairs = try db.query(
                """
                SELECT lang_b, word_b, source FROM pair WHERE lang_a = ?1 AND word_a = ?2
                UNION ALL
                SELECT lang_a, word_a, source FROM pair WHERE lang_b = ?1 AND word_b = ?2
                """,
                [language.code, word]
            ) { row in (Language(rawValue: row.string(0)!), row.string(1)!, row.string(2)!) }
            for (lang, target, source) in pairs {
                guard let lang, lang != language, !(shown[lang]?.contains(target) ?? false) else { continue }
                if let i = other[lang]?.firstIndex(where: { $0.word == target }) {
                    other[lang]![i].sources.append(source)
                } else {
                    other[lang, default: []].append(OtherTranslation(word: target, sources: [source]))
                }
            }
            // Pairs two sources agree on first.
            other = other.mapValues { $0.sorted { ($0.sources.count, $1.word) > ($1.sources.count, $0.word) } }
            let conjugation = try db.query(
                "SELECT tables FROM conjugation WHERE lang = ?1 AND word = ?2", [language.code, word]
            ) { Conjugation(language: language, json: $0.string(0)!) }.first ?? nil
            return Article(
                language: language, word: word, entries: entries, meanings: meanings,
                otherTranslations: other, conjugation: conjugation
            )
        }
    }

    /// The meanings a word belongs to, best first: meanings with words in more languages, then those named
    /// in the first definitions of the word's entries (anar is "to go": "go" before "head"), then
    /// Wiktionary's order.
    /// Within a language, plain words come before ones with usage labels.
    private func meanings(for word: String, in language: Language, glosses: [String]) throws -> [Meaning] {
        var byID: [Int64: Meaning] = [:]
        var order: [Int64] = []
        _ = try db.query(
            """
            SELECT m.id, m.en, m.pos, m.gloss, w.lang, w.word, w.note
            FROM meaning m JOIN meaning_word w ON w.meaning_id = m.id
            WHERE m.id IN (SELECT meaning_id FROM meaning_word WHERE lang = ?1 AND word = ?2)
            ORDER BY m.id, w.rowid
            """,
            [language.code, word]
        ) { row in
            let id = row.int(0)
            if byID[id] == nil {
                byID[id] = Meaning(id: id, english: row.string(1)!, partOfSpeech: row.string(2)!, gloss: row.string(3)!, words: [:])
                order.append(id)
            }
            if let lang = Language(rawValue: row.string(4)!) {
                byID[id]!.words[lang, default: []].append(Term(row.string(5)!, note: row.string(6)))
            }
        }
        let others = Language.allCases.filter { $0 != language }
        // Definitions of English words are written in English too, but naming themselves means nothing there.
        let glossWords = language == .english ? [] : glosses.map { Self.words(in: $0) }
        return order.enumerated().map { index, id in
            var meaning = byID[id]!
            meaning.words = meaning.words.mapValues { terms in
                terms.enumerated().sorted { a, b in
                    (Self.labelled(a.element), a.offset) < (Self.labelled(b.element), b.offset)
                }.map(\.element)
            }
            return (meaning, index)
        }
        .sorted { a, b in
            let la = others.filter { a.0.words[$0] != nil }.count, lb = others.filter { b.0.words[$0] != nil }.count
            if la != lb { return la > lb }
            // The earlier the definition that names it, the better.
            let ga = glossWords.firstIndex { Self.named(a.0.english, in: $0) } ?? 9
            let gb = glossWords.firstIndex { Self.named(b.0.english, in: $0) } ?? 9
            return ga != gb ? ga < gb : a.1 < b.1
        }
        .map(\.0)
    }

    private static func words(in text: String) -> [String] {
        text.lowercased().split(whereSeparator: { !$0.isLetter && $0 != "'" && $0 != "-" }).map(String.init)
    }

    /// Whether an English headword ("go", "be bored") appears as whole words in a definition.
    private static func named(_ english: String, in glossWords: [String]) -> Bool {
        let target = words(in: english)
        guard !target.isEmpty, glossWords.count >= target.count else { return false }
        return (0...(glossWords.count - target.count)).contains { Array(glossWords[$0..<$0 + target.count]) == target }
    }

    /// Words with a usage label (colloquial, a region) sort after plain ones. Gender alone doesn't count.
    private static func labelled(_ term: Term) -> Int {
        guard let note = term.note else { return 0 }
        return ["m", "f", "n", "pl", "m, pl", "f, pl"].contains(note) ? 0 : 1
    }

    /// Words this one may be a form of: inflected forms from Wiktionary, then the verb without its pronoun.
    private func baseWords(for word: String, in language: Language) throws -> [(String, String?)] {
        var bases: [(String, String?)] = try locked {
            try db.query(
                "SELECT lemma, note FROM headword WHERE fold = ?1 AND lang = ?2 AND word = ?3 AND lemma != ''",
                [fold(word), language.code, word]
            ) { row in (row.string(0)!, row.string(1).map(expandFormNote)) }
        }
        if let verb = Self.withoutPronoun(word, in: language) {
            bases.append((verb, "pronominal"))
        }
        return bases
    }

    /// fer-se → fer, anar-se'n → anar, alzarsi → alzare, irse → ir, se souvenir → souvenir.
    static func withoutPronoun(_ word: String, in language: Language) -> String? {
        switch language {
        case .catalan:
            for suffix in ["-se'n", "-se’n", "-se", "'s", "’s", "-ne", "-'n", "-’n"] where word.hasSuffix(suffix) {
                return String(word.dropLast(suffix.count))
            }
        case .spanish:
            for ending in ["arse", "erse", "irse", "írse"] where word.hasSuffix(ending) {
                return String(word.dropLast(2))
            }
        case .italian:
            for ending in ["arsi", "ersi", "irsi"] where word.hasSuffix(ending) {
                return String(word.dropLast(2)) + "e"
            }
        case .french:
            // se souvenir → souvenir, s'asseoir → asseoir.
            for prefix in ["se ", "s'", "s’"] where word.hasPrefix(prefix) {
                return String(word.dropFirst(prefix.count))
            }
        case .english:
            break
        }
        return nil
    }

    /// Build date and sources, from the `meta` table.
    public func info() throws -> [String: String] {
        try locked {
            Dictionary(uniqueKeysWithValues: try db.query("SELECT key, value FROM meta") { ($0.string(0)!, $0.string(1)!) })
        }
    }
}

/// Writes rows into a new database. Used by tests to build small fixture dictionaries.
public final class SQLiteBuilder {
    let connection: SQLiteConnection

    init(connection: SQLiteConnection) {
        self.connection = connection
    }

    public func execute(_ sql: String) throws {
        try connection.execute(sql)
    }
}
