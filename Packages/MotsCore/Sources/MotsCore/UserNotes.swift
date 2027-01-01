import Foundation

/// Your additions to one word: a note, your own translations, and translations you hid as wrong.
public struct UserEntry: Codable, Hashable, Sendable {
    public var note: String = ""
    /// By language code ("it"), in the order you added them.
    public var translations: [String: [String]] = [:]
    /// Translations you marked as wrong, by language code.
    public var hidden: [String: [String]] = [:]
    public var updated = Date()

    public init() {}

    /// Fields a file doesn't have keep their defaults, so that a field added later doesn't make old notes unreadable.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        translations = try c.decodeIfPresent([String: [String]].self, forKey: .translations) ?? [:]
        hidden = try c.decodeIfPresent([String: [String]].self, forKey: .hidden) ?? [:]
        updated = try c.decodeIfPresent(Date.self, forKey: .updated) ?? .distantPast
    }

    public var isEmpty: Bool {
        note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && translations.values.allSatisfy(\.isEmpty) && hidden.values.allSatisfy(\.isEmpty)
    }

    public func translations(in language: Language) -> [String] { translations[language.code] ?? [] }
    public func isHidden(_ word: String, in language: Language) -> Bool { hidden[language.code]?.contains(word) ?? false }
}

/// All your notes and corrections, in one JSON file kept apart from the dictionary database, so rebuilding the
/// database never touches them. Value type: load, change, save.
public struct UserNotes: Codable, Hashable, Sendable {
    /// Keyed by "ca:enyorar".
    public private(set) var entries: [String: UserEntry] = [:]

    public init() {}

    static func key(_ word: String, _ language: Language) -> String { "\(language.code):\(word)" }

    public func entry(for word: String, in language: Language) -> UserEntry? {
        entries[Self.key(word, language)]
    }

    public mutating func update(_ word: String, in language: Language, _ change: (inout UserEntry) -> Void) {
        let key = Self.key(word, language)
        var entry = entries[key] ?? UserEntry()
        change(&entry)
        entry.translations = entry.translations.filter { !$0.value.isEmpty }
        entry.hidden = entry.hidden.filter { !$0.value.isEmpty }
        entry.updated = Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))  // whole seconds, as saved
        entries[key] = entry.isEmpty ? nil : entry
    }

    public mutating func setNote(_ note: String, for word: String, in language: Language) {
        update(word, in: language) { $0.note = note }
    }

    public mutating func addTranslation(_ translation: String, in target: Language, for word: String, in language: Language) {
        let clean = translation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        update(word, in: language) { entry in
            if !entry.translations(in: target).contains(clean) { entry.translations[target.code, default: []].append(clean) }
        }
    }

    public mutating func removeTranslation(_ translation: String, in target: Language, for word: String, in language: Language) {
        update(word, in: language) { $0.translations[target.code]?.removeAll { $0 == translation } }
    }

    public mutating func setHidden(_ hidden: Bool, _ translation: String, in target: Language, for word: String, in language: Language) {
        update(word, in: language) { entry in
            entry.hidden[target.code, default: []].removeAll { $0 == translation }
            if hidden { entry.hidden[target.code]!.append(translation) }
        }
    }

    /// Your words starting with `query` (accents and case ignored): searchable like the dictionary's.
    public func search(_ query: String, in language: Language? = nil) -> [SearchHit] {
        let key = fold(query)
        guard !key.isEmpty else { return [] }
        return entries.compactMap { id, entry -> SearchHit? in
            guard let colon = id.firstIndex(of: ":"), let lang = Language(rawValue: String(id[..<colon])),
                  language == nil || language == lang else { return nil }
            let word = String(id[id.index(after: colon)...])
            guard fold(word).hasPrefix(key) else { return nil }
            let gloss = Language.allCases.flatMap { entry.translations(in: $0) }.prefix(3).joined(separator: ", ")
            return SearchHit(language: lang, word: word, lemma: nil, note: gloss.isEmpty ? entry.note : gloss)
        }
        .sorted { ($0.word.count, $0.word) < ($1.word.count, $1.word) }
    }

    // MARK: File

    /// The notes file's contents made no sense. It was moved to `copy`, so saving new notes can't overwrite it.
    public struct Damaged: Error {
        public let copy: URL
    }

    /// The saved notes, or none if there is no file yet. Throws `Damaged`, or the reading error when the file is there
    /// but can't be read now: don't save over it then.
    public static func load(from url: URL) throws -> UserNotes {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return UserNotes()
        }
        do {
            return try JSONDecoder.notes.decode(UserNotes.self, from: data)
        } catch {
            let name = "\(url.deletingPathExtension().lastPathComponent)-damaged-\(UUID().uuidString).json"
            let copy = url.deletingLastPathComponent().appending(path: name)
            try FileManager.default.moveItem(at: url, to: copy)
            throw Damaged(copy: copy)
        }
    }

    public func save(to url: URL) throws {
        try JSONEncoder.notes.encode(self).write(to: url, options: .atomic)
    }
}

extension JSONEncoder {
    static var notes: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

extension JSONDecoder {
    static var notes: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
