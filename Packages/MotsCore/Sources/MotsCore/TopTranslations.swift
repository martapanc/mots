import Foundation

extension Article {
    /// The best few translations into `target`: yours first, then the first word of each meaning (in the
    /// article's order), then the meanings' other words, then the word lists. Hidden ones are left out.
    public func topTranslations(to target: Language, notes: UserEntry? = nil, limit: Int = 3) -> [String] {
        var out: [String] = []
        func add(_ word: String) {
            guard !out.contains(word), !(notes?.isHidden(word, in: target) ?? false) else { return }
            out.append(word)
        }
        notes?.translations(in: target).forEach(add)
        let lists = meanings.compactMap { $0.words[target]?.map(\.word) }
        lists.compactMap(\.first).forEach(add)
        lists.flatMap { $0.dropFirst() }.forEach(add)
        otherTranslations[target]?.map(\.word).forEach(add)
        return Array(out.prefix(limit))
    }
}

/// Text for Practica's importer: a header row naming the two languages ("català<TAB>italiano"), then one word
/// per line with its meanings after a tab ("enyorar<TAB>mancare / bramare"). Practica skips the header (it knows
/// these language names), and the header keeps even a single word at two lines, so Practica's share extension
/// always hands the text to its importer instead of taking the whole line as one word.
public enum PracticaExport {
    public static func text(_ rows: [(word: String, translations: [String])], from: Language, to: Language) -> String {
        let lines = rows.filter { !$0.translations.isEmpty }
            .map { "\(clean($0.word))\t\($0.translations.map(clean).joined(separator: " / "))" }
        return (["\(from.name)\t\(to.name)"] + lines).joined(separator: "\n") + "\n"
    }

    private static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: "\t", with: " ").replacingOccurrences(of: "\n", with: " ")
    }
}
