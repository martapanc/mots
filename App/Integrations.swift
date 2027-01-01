import CoreSpotlight
import Foundation
import MotsCore
import WidgetKit

extension Notification.Name {
    /// The word of the day's list was just rewritten.
    static let motsSnapshotWritten = Notification.Name("motsSnapshotWritten")
}

/// Keeps Spotlight and the widget in step with favourites, history and your notes.
@MainActor
enum Integrations {
    private static var pending: Task<Void, Never>?

    /// Debounced: many changes in a row (typing a note) refresh once.
    static func refresh(_ model: AppModel) {
        let previous = pending
        previous?.cancel()
        guard let dictionary = model.dictionary else { return }
        let favourites = model.favourites, history = model.history, notes = model.notes
        pending = Task {
            try? await Task.sleep(for: .seconds(1))
            // One at a time: an older refresh that finished last would put old words back.
            await previous?.value
            guard !Task.isCancelled else { return }
            await Task.detached(priority: .utility) {
                writeSnapshot(dictionary: dictionary, favourites: favourites, notes: notes)
                await indexSpotlight(dictionary: dictionary, refs: favourites + history, notes: notes)
            }.value
            WidgetCenter.shared.reloadAllTimelines()
            NotificationCenter.default.post(name: .motsSnapshotWritten, object: nil)
        }
    }

    /// Starter words for the word of the day, until there are enough favourites for a month.
    nonisolated static let starterWords = [
        "enyorar", "mandra", "gaudir", "xerrar", "aviat", "potser", "tafaner", "embolic", "berenar", "petó",
        "mirall", "rellotge", "guineu", "cargol", "bolet", "aixeta", "tovallola", "escombraries", "gairebé",
        "sobretot", "rentadora", "estovalles", "xai", "eixugar", "avorrir-se", "adonar-se", "llevar-se",
        "trobar a faltar", "a poc a poc", "de debò",
    ]

    /// The two languages shown next to a word: Catalan ↔ Italian first, then Spanish.
    nonisolated static func companions(of language: Language) -> [Language] {
        switch language {
        case .catalan: [.italian, .spanish]
        case .italian: [.catalan, .spanish]
        case .spanish: [.catalan, .italian]
        case .french: [.italian, .catalan]
        case .english: [.catalan, .italian]
        }
    }

    nonisolated private static func writeSnapshot(dictionary: MotsDictionary, favourites: [WordRef], notes: UserNotes) {
        let fromFavourites = !favourites.isEmpty
        let refs = DailyWords.round(
            favourites: Array(favourites.prefix(60)),
            starters: starterWords.map { WordRef(language: .catalan, word: $0) }
        )
        let words: [WidgetSnapshot.Word] = refs.compactMap { ref in
            guard let article = try? dictionary.article(for: ref.word, in: ref.language) else { return nil }
            let mine = notes.entry(for: ref.word, in: ref.language)
            let translations = companions(of: ref.language).map { language in
                WidgetSnapshot.Translation(language: language, words: article.topTranslations(to: language, notes: mine))
            }.filter { !$0.words.isEmpty }
            return translations.isEmpty ? nil : WidgetSnapshot.Word(language: ref.language, word: ref.word, translations: translations)
        }
        let snapshot = WidgetSnapshot(fromFavourites: fromFavourites, words: words)
        try? JSONEncoder().encode(snapshot).write(to: SharedStore.snapshotURL, options: .atomic)
    }

    /// Favourites, recent words and your own words, searchable from Spotlight.
    nonisolated private static func indexSpotlight(dictionary: MotsDictionary, refs: [WordRef], notes: UserNotes) async {
        var seen = Set<WordRef>()
        var all = refs.filter { seen.insert($0).inserted }
        for key in notes.entries.keys {
            guard let colon = key.firstIndex(of: ":"), let language = Language(rawValue: String(key[..<colon])) else { continue }
            let ref = WordRef(language: language, word: String(key[key.index(after: colon)...]))
            if seen.insert(ref).inserted { all.append(ref) }
        }
        let items = all.prefix(300).map { ref -> CSSearchableItem in
            let attributes = CSSearchableItemAttributeSet(contentType: .text)
            attributes.title = ref.word
            let mine = notes.entry(for: ref.word, in: ref.language)
            if let article = try? dictionary.article(for: ref.word, in: ref.language) {
                attributes.contentDescription = companions(of: ref.language).compactMap { language in
                    let words = article.topTranslations(to: language, notes: mine)
                    return words.isEmpty ? nil : "\(language.short): \(words.joined(separator: ", "))"
                }.joined(separator: " · ")
            }
            attributes.keywords = [ref.language.name]
            return CSSearchableItem(uniqueIdentifier: ref.id, domainIdentifier: "words", attributeSet: attributes)
        }
        let index = CSSearchableIndex.default()
        try? await index.deleteSearchableItems(withDomainIdentifiers: ["words"])
        try? await index.indexSearchableItems(Array(items))
    }

    /// The word a Spotlight result stands for ("ca:enyorar").
    static func ref(fromSpotlightID id: String) -> WordRef? {
        guard let colon = id.firstIndex(of: ":"), let language = Language(rawValue: String(id[..<colon])) else { return nil }
        return WordRef(language: language, word: String(id[id.index(after: colon)...]))
    }
}
