/// One search result: a headword, a word known only from translations, or an inflected form.
public struct SearchHit: Hashable, Sendable, Identifiable {
    public var language: Language
    public var word: String
    /// For an inflected form: the word it belongs to (open that one).
    public var lemma: String?
    /// A short gloss for a headword, or the grammar of a form ("1st person singular present indicative").
    public var note: String?

    public var id: String { "\(language.code)|\(word)|\(lemma ?? "")" }
    /// The word to open when the hit is tapped.
    public var target: String { lemma ?? word }
}

/// One Wiktionary entry: a word with one part of speech.
public struct Entry: Hashable, Sendable, Identifiable {
    public var id: Int64
    public var word: String
    public var partOfSpeech: String
    /// Headline as Wiktionary prints it, with gender and plural: "casa f (plural cases)".
    public var head: String?
    public var ipa: String?
    public var senses: [Sense]
}

public struct Sense: Hashable, Sendable, Codable {
    public var gloss: String
    public var tags: [String]
    public var examples: [Example]

    enum CodingKeys: String, CodingKey { case gloss = "g", tags = "t", examples = "x" }

    public init(gloss: String, tags: [String] = [], examples: [Example] = []) {
        self.gloss = gloss
        self.tags = tags
        self.examples = examples
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        gloss = try c.decode(String.self, forKey: .gloss)
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
        examples = (try c.decodeIfPresent([[String]].self, forKey: .examples) ?? []).map {
            Example(text: $0.first ?? "", translation: $0.count > 1 && !$0[1].isEmpty ? $0[1] : nil)
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(gloss, forKey: .gloss)
        if !tags.isEmpty { try c.encode(tags, forKey: .tags) }
        if !examples.isEmpty { try c.encode(examples.map { [$0.text, $0.translation ?? ""] }, forKey: .examples) }
    }
}

public struct Example: Hashable, Sendable {
    public var text: String
    public var translation: String?
}

/// A word in a translation, with a note such as "f", "colloquial" or "Valencia".
public struct Term: Hashable, Sendable, Identifiable {
    public var word: String
    public var note: String?
    public var id: String { word + "|" + (note ?? "") }

    public init(_ word: String, note: String? = nil) {
        self.word = word
        self.note = note
    }
}

/// A meaning shared across the four languages (one row of an English Wiktionary translation table).
public struct Meaning: Hashable, Sendable, Identifiable {
    public var id: Int64
    /// The English headword the meaning comes from ("miss").
    public var english: String
    public var partOfSpeech: String
    /// What the meaning is ("to feel the absence of").
    public var gloss: String
    public var words: [Language: [Term]]

    /// The words in the other languages, in display order.
    public func translations(from language: Language) -> [(Language, [Term])] {
        Language.allCases.filter { $0 != language }.compactMap { lang in
            words[lang].flatMap { $0.isEmpty ? nil : (lang, $0) }
        }
    }
}

/// A translation from a plain word list, with no meaning attached.
public struct OtherTranslation: Hashable, Sendable, Identifiable {
    public var word: String
    /// "apertium", "itwikt".
    public var sources: [String]
    public var id: String { word }
}

/// How a search word led to another word's page.
public struct Redirect: Hashable, Sendable {
    public var word: String
    /// Grammar of the form ("1st person singular present indicative") or "pronominal".
    public var note: String?
}

/// Everything the dictionary has for one word in one language: the page the app shows.
public struct Article: Sendable {
    public var language: Language
    /// The word shown: after following an inflected form or a pronominal verb to its base word.
    public var word: String
    /// Set when the search word led here: "vaig" → anar ("1st person singular present indicative").
    public var arrivedFrom: Redirect?
    /// Words this one is also a form of, when it has a page of its own (fatto → fare, past participle).
    public var alsoFormOf: [Redirect] = []
    public var entries: [Entry]
    public var meanings: [Meaning]
    /// Translations only the word lists have, by language; words already in `meanings` are left out.
    public var otherTranslations: [Language: [OtherTranslation]]
    /// The verb's conjugation table, when the dictionary has one.
    public var conjugation: Conjugation?

    public var isEmpty: Bool { entries.isEmpty && meanings.isEmpty && otherTranslations.isEmpty }
}
