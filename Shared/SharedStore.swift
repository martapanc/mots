import Foundation
import MotsCore

/// Storage shared by the app, the share extension and the widget (App Group `group.com.martacodes.mots`):
/// favourites and history (shared defaults), your notes (notes.json) and the widget's snapshot (widget.json).
enum SharedStore {
    static let group = "group.com.martacodes.mots"
    /// Set by the "Look up a word" intent ("ca:enyorar", or ":enyorar" when the language isn't known); the app
    /// opens the word and clears it.
    static let pendingLookupKey = "pendingLookup"

    /// UserDefaults is thread-safe, though not marked Sendable.
    nonisolated(unsafe) static let defaults = UserDefaults(suiteName: group) ?? .standard

    /// The App Group container, or Application Support when the group isn't available (unsigned builds).
    static var root: URL {
        let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
            ?? URL.applicationSupportDirectory.appending(path: "Mots")
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static var notesURL: URL { root.appending(path: "notes.json") }
    static var snapshotURL: URL { root.appending(path: "widget.json") }

    /// The dictionary inside the app bundle. An extension lives in Mots.app/PlugIns/X.appex and reads the
    /// app's copy, so the 240 MB file is never duplicated.
    static var databaseURL: URL? {
        if let url = Bundle.main.url(forResource: "mots", withExtension: "sqlite") { return url }
        let app = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        let url = app.appending(path: "mots.sqlite")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// The link that opens a word in the app (widget, Spotlight): mots://word/ca/enyorar.
    static func url(for ref: WordRef) -> URL {
        var components = URLComponents()
        components.scheme = "mots"
        components.host = "word"
        components.path = "/\(ref.language.code)/\(ref.word)"
        return components.url!
    }

    static func ref(from url: URL) -> WordRef? {
        guard url.scheme == "mots", url.host == "word" else { return nil }
        let parts = url.path.split(separator: "/", maxSplits: 1).map(String.init)
        guard parts.count == 2, let language = Language(rawValue: parts[0]) else { return nil }
        return WordRef(language: language, word: parts[1])
    }
}

/// A word in one language: what history, favourites and navigation hold.
struct WordRef: Codable, Hashable, Identifiable {
    var language: Language
    var word: String
    var id: String { "\(language.code):\(word)" }
}

/// What the widget shows: words with a few translations, written by the app.
struct WidgetSnapshot: Codable {
    struct Word: Codable, Hashable {
        var language: Language
        var word: String
        /// Two other languages, each with up to three translations.
        var translations: [Translation]
    }

    struct Translation: Codable, Hashable {
        var language: Language
        var words: [String]
    }

    /// True when these are your favourites; false for the starter list.
    var fromFavourites: Bool
    var words: [Word]

    static func load() -> WidgetSnapshot? {
        guard let data = try? Data(contentsOf: SharedStore.snapshotURL) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    /// The word for a given day: the same all day, a different one each day.
    func word(for date: Date) -> Word? {
        guard !words.isEmpty else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        return words[day % words.count]
    }
}
