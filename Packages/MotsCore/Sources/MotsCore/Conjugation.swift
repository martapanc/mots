import Foundation

/// A verb's conjugation table (Catalan for now), as stored in the `conjugation` table.
public struct Conjugation: Hashable, Sendable {
    public struct Tense: Hashable, Sendable, Identifiable {
        public var id: String
        public var mood: String
        public var name: String
        /// Six slots: 1sg 2sg 3sg 1pl 2pl 3pl. Each may have variants (Valencian, Balearic…), or be empty.
        public var forms: [[String]]
    }

    public var language: Language
    public var infinitive: String
    public var gerund: String?
    /// Past participle: masculine singular, feminine singular, masculine plural, feminine plural.
    public var participles: [String]
    public var tenses: [Tense]

    /// Labels for the six slots.
    public var persons: [String] {
        switch language {
        case .catalan: ["jo", "tu", "ell, ella, vostè", "nosaltres", "vosaltres", "ells, elles, vostès"]
        case .italian: ["io", "tu", "lui, lei", "noi", "voi", "loro"]
        case .spanish: ["yo", "tú", "él, ella, usted", "nosotros", "vosotros", "ellos, ellas, ustedes"]
        case .french: ["je", "tu", "il, elle, on", "nous", "vous", "ils, elles"]
        case .english: ["I", "you", "he, she", "we", "you", "they"]
        }
    }

    /// Display order and names of the stored tenses (Catalan names).
    static let catalanTenses: [(key: String, mood: String, name: String)] = [
        ("ind.pres", "Indicatiu", "Present"),
        ("ind.impf", "Indicatiu", "Imperfet"),
        ("ind.pret", "Indicatiu", "Passat simple"),
        ("ind.fut", "Indicatiu", "Futur"),
        ("ind.cond", "Indicatiu", "Condicional"),
        ("subj.pres", "Subjuntiu", "Present"),
        ("subj.impf", "Subjuntiu", "Imperfet"),
        ("imp", "Imperatiu", "Imperatiu"),
    ]

    /// Parses the stored JSON; nil if it holds no finite forms.
    init?(language: Language, json: String) {
        guard let object = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any],
              let infinitive = object["inf"] as? String else { return nil }
        self.language = language
        self.infinitive = infinitive
        gerund = object["ger"] as? String
        participles = (object["pp"] as? [String]) ?? []
        tenses = Self.catalanTenses.compactMap { key, mood, name in
            guard let forms = object[key] as? [[String]], forms.count == 6 else { return nil }
            return Tense(id: key, mood: mood, name: name, forms: forms)
        }
        guard !tenses.isEmpty else { return nil }
        // Catalan's everyday past: the present of the auxiliary "anar" + infinitive (vaig parlar).
        if language == .catalan {
            let auxiliary = ["vaig", "vas", "va", "vam", "vau", "van"]
            let past = Tense(id: "ind.perif", mood: "Indicatiu", name: "Passat perifràstic",
                             forms: auxiliary.map { ["\($0) \(infinitive)"] })
            let at = (tenses.firstIndex { $0.id == "ind.pret" } ?? tenses.count - 1) + 1
            tenses.insert(past, at: min(at, tenses.count))
        }
    }
}
