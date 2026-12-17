import Foundation
import MotsCore
import Observation

/// A word in one language: what history, favourites and navigation hold.
struct WordRef: Codable, Hashable, Identifiable {
    var language: Language
    var word: String
    var id: String { "\(language.code):\(word)" }
}

/// The app's state: the dictionary, navigation, history and favourites (kept in UserDefaults).
@MainActor @Observable
final class AppModel {
    let dictionary: MotsDictionary?
    let loadError: String?
    var path: [WordRef] = []
    private(set) var history: [WordRef]
    private(set) var favourites: [WordRef]

    /// Exact matches in these languages come first, in this order.
    let preferred: [Language] = [.catalan, .italian, .spanish, .english]

    private let defaults: UserDefaults
    private static let historyLimit = 100

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        history = Self.load("history", from: defaults)
        favourites = Self.load("favourites", from: defaults)
        do {
            guard let url = Bundle.main.url(forResource: "mots", withExtension: "sqlite") else {
                throw CocoaError(.fileNoSuchFile)
            }
            dictionary = try MotsDictionary(path: url.path)
            loadError = nil
        } catch {
            dictionary = nil
            loadError = "The dictionary file is missing or damaged (\(error))."
        }
    }

    func open(_ ref: WordRef) {
        path.append(ref)
    }

    /// Called when a word's page appears: it moves to the top of the history.
    func visited(_ ref: WordRef) {
        history.removeAll { $0 == ref }
        history.insert(ref, at: 0)
        if history.count > Self.historyLimit { history.removeLast(history.count - Self.historyLimit) }
        save(history, as: "history")
    }

    func removeFromHistory(at offsets: IndexSet) {
        history.remove(atOffsets: offsets)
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

    private static func load(_ key: String, from defaults: UserDefaults) -> [WordRef] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([WordRef].self, from: data)) ?? []
    }

    private func save(_ refs: [WordRef], as key: String) {
        defaults.set(try? JSONEncoder().encode(refs), forKey: key)
    }
}
