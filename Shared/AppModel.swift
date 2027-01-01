import Foundation
import MotsCore
import Observation

/// The state the app and the share extension share: the dictionary, navigation, history, favourites (shared
/// defaults in the App Group) and your notes (notes.json in the App Group).
@MainActor @Observable
final class AppModel {
    let dictionary: MotsDictionary?
    let loadError: String?
    var path: [WordRef] = []
    private(set) var history: [WordRef]
    private(set) var favourites: [WordRef]
    private(set) var notes = UserNotes()
    /// What to tell you when your notes can't be read or saved.
    var notesError: String?

    /// Exact matches in these languages come first, in this order.
    let preferred: [Language] = [.catalan, .italian, .spanish, .french, .english]

    /// Called after favourites, history or notes change (the app refreshes Spotlight and the widget).
    @ObservationIgnored var onChange: (() -> Void)?

    private let defaults: UserDefaults
    private static let historyLimit = 100

    init(defaults: UserDefaults = SharedStore.defaults) {
        self.defaults = defaults
        history = Self.load("history", from: defaults)
        favourites = Self.load("favourites", from: defaults)
        do {
            guard let url = SharedStore.databaseURL else { throw CocoaError(.fileNoSuchFile) }
            dictionary = try MotsDictionary(path: url.path)
            loadError = nil
        } catch {
            dictionary = nil
            loadError = "The dictionary file is missing or damaged (\(error))."
        }
        reloadNotes()
    }

    /// Picks up changes another process made (the share extension adds to history, for example).
    func reloadShared() {
        history = Self.load("history", from: defaults)
        favourites = Self.load("favourites", from: defaults)
        reloadNotes()
    }

    private func reloadNotes() {
        do {
            notes = try UserNotes.load(from: SharedStore.notesURL)
        } catch let damaged as UserNotes.Damaged {
            notesError = "The notes file was damaged. It was kept as \(damaged.copy.lastPathComponent)."
        } catch {
            notesError = "Your notes can’t be read right now: \(error.localizedDescription)"
        }
    }

    func open(_ ref: WordRef) {
        path.append(ref)
    }

    // MARK: Search

    /// Your own words that match, then the dictionary's (without repeating yours).
    func search(_ query: String, in scope: Language?) async -> [SearchHit] {
        guard let dictionary else { return [] }
        let preferred = preferred
        let found = await Task.detached(priority: .userInitiated) {
            (try? dictionary.search(query, in: scope, preferred: preferred)) ?? []
        }.value
        let mine = notes.search(query, in: scope)
        return mine + found.filter { hit in !mine.contains { $0.language == hit.language && $0.word == hit.word } }
    }

    func article(for ref: WordRef) async -> Article? {
        guard let dictionary else { return nil }
        return await Task.detached(priority: .userInitiated) {
            try? dictionary.article(for: ref.word, in: ref.language)
        }.value
    }

    // MARK: History and favourites

    /// Called when a word's page appears: it moves to the top of the history.
    func visited(_ ref: WordRef) {
        history.removeAll { $0 == ref }
        history.insert(ref, at: 0)
        if history.count > Self.historyLimit { history.removeLast(history.count - Self.historyLimit) }
        save(history, as: "history")
    }

    func removeFromHistory(at offsets: IndexSet) {
        let shown = Array(history.prefix(30))
        let removed = offsets.map { shown[$0] }
        history.removeAll { removed.contains($0) }
        save(history, as: "history")
    }

    func clearHistory() {
        history = []
        save(history, as: "history")
    }

    func isFavourite(_ ref: WordRef) -> Bool { favourites.contains(ref) }

    func toggleFavourite(_ ref: WordRef) {
        if let i = favourites.firstIndex(of: ref) {
            favourites.remove(at: i)
        } else {
            favourites.insert(ref, at: 0)
        }
        save(favourites, as: "favourites")
    }

    func removeFromFavourites(at offsets: IndexSet) {
        favourites.remove(atOffsets: offsets)
        save(favourites, as: "favourites")
    }

    // MARK: Notes

    func userEntry(for ref: WordRef) -> UserEntry? {
        notes.entry(for: ref.word, in: ref.language)
    }

    /// Changes the notes as they are on disk now (the share extension may have added some) and saves them. Nothing is
    /// written when the file is there but can't be read.
    func saveNotes(_ change: (inout UserNotes) -> Void) throws {
        var latest = notes
        do { latest = try UserNotes.load(from: SharedStore.notesURL) } catch is UserNotes.Damaged {}
        change(&latest)
        try latest.save(to: SharedStore.notesURL)
        notes = latest
        onChange?()
    }

    /// `saveNotes`, with a failure shown by the root view's alert.
    func updateNotes(_ change: (inout UserNotes) -> Void) {
        do { try saveNotes(change) } catch { notesError = "The change wasn’t saved: \(error.localizedDescription)" }
    }

    // MARK: Storage

    private static func load(_ key: String, from defaults: UserDefaults) -> [WordRef] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([WordRef].self, from: data)) ?? []
    }

    private func save(_ refs: [WordRef], as key: String) {
        defaults.set(try? JSONEncoder().encode(refs), forKey: key)
        onChange?()
    }
}
