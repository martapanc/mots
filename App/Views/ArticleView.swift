import MotsCore
import SwiftUI

/// A word's page: translations grouped by meaning, other translations, then Wiktionary's definitions.
struct ArticleView: View {
    @Environment(AppModel.self) private var model
    let ref: WordRef
    @State private var article: Article?
    @State private var showAllMeanings = false
    @State private var glosbe: URL?

    /// Meanings shown before "Show all".
    private let firstMeanings = 6

    var body: some View {
        List {
            if let article {
                header(article)
                if article.isEmpty {
                    ContentUnavailableView {
                        Label("Not in the dictionary", systemImage: "book.closed")
                    } description: {
                        Text("Mots has nothing for “\(ref.word)” yet.")
                    } actions: {
                        Button("Look it up on Glosbe") { glosbe = glosbeURL(to: Glosbe.defaultTarget(for: ref.language)) }
                    }
                    .listRowBackground(Color.clear)
                } else {
                    meanings(article)
                    otherTranslations(article)
                    definitions(article)
                    Section {
                        Button("Look it up on Glosbe", systemImage: "safari") {
                            glosbe = glosbeURL(to: Glosbe.defaultTarget(for: article.language))
                        }
                    } footer: {
                        Text("Translations from Wiktionary (CC BY-SA) and Apertium (GPL).")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(article?.word ?? ref.word)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .sheet(item: $glosbe) { SafariView(url: $0).ignoresSafeArea() }
        .task(id: ref) { await load() }
    }

    // MARK: Sections

    @ViewBuilder private func header(_ article: Article) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(article.word).font(.largeTitle.weight(.bold))
                    LanguageBadge(language: article.language)
                }
                if let entry = article.entries.first {
                    // Wiktionary's headline, without the pronunciation notes it sometimes adds after a ";".
                    if let head = entry.head?.components(separatedBy: "; ").first, head != entry.word {
                        Text(head).font(.subheadline).foregroundStyle(.secondary)
                    }
                    if let ipa = entry.ipa {
                        Text(ipa).font(.subheadline.monospaced()).foregroundStyle(.secondary)
                    }
                }
                if let from = article.arrivedFrom {
                    Label {
                        Text("**\(from.word)**: \(from.note == "pronominal" ? "pronominal form" : (from.note ?? "a form")) of **\(article.word)**")
                    } icon: {
                        Image(systemName: "arrow.turn.down.right")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
            ForEach(article.alsoFormOf, id: \.self) { base in
                Button { model.open(WordRef(language: article.language, word: base.word)) } label: {
                    HStack {
                        Text("Also \(base.note ?? "a form") of ") + Text(base.word).fontWeight(.semibold)
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder private func meanings(_ article: Article) -> some View {
        if !article.meanings.isEmpty {
            let shown = showAllMeanings ? article.meanings : Array(article.meanings.prefix(firstMeanings))
            Section {
                ForEach(shown) { meaning in
                    MeaningRow(meaning: meaning, from: article.language)
                }
                if article.meanings.count > firstMeanings && !showAllMeanings {
                    Button("Show all \(article.meanings.count) meanings") { showAllMeanings = true }
                }
            } header: {
                Text("Translations")
            }
        }
    }

    @ViewBuilder private func otherTranslations(_ article: Article) -> some View {
        let languages = article.otherTranslations.keys.sorted()
        if !languages.isEmpty {
            Section {
                ForEach(languages) { language in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        LanguageBadge(language: language)
                        FlowLayout {
                            ForEach(article.otherTranslations[language]!.prefix(12)) { other in
                                TermChip(language: language, word: other.word, faded: other.sources.count < 2)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            } header: {
                Text("Other translations")
            } footer: {
                Text("From word lists, not tied to a meaning: check them.")
            }
        }
    }

    @ViewBuilder private func definitions(_ article: Article) -> some View {
        ForEach(article.entries) { entry in
            Section {
                ForEach(Array(entry.senses.enumerated()), id: \.offset) { index, sense in
                    SenseRow(number: index + 1, sense: sense)
                }
            } header: {
                Text(article.entries.count > 1 ? "\(entry.partOfSpeech) · \(entry.head ?? entry.word)" : entry.partOfSpeech)
                    .lineLimit(2)
            }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        let current = WordRef(language: ref.language, word: article?.word ?? ref.word)
        if article?.isEmpty == false {
            ToolbarItem(placement: .topBarTrailing) {
                Button(
                    model.isFavourite(current) ? "Remove from favourites" : "Add to favourites",
                systemImage: model.isFavourite(current) ? "star.fill" : "star"
                ) { model.toggleFavourite(current) }
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu("Glosbe", systemImage: "safari") {
                ForEach(Language.allCases.filter { $0 != ref.language }) { target in
                    Button("\(ref.language.short) → \(target.short) on Glosbe") { glosbe = glosbeURL(to: target) }
                }
            }
        }
    }

    private func glosbeURL(to target: Language) -> URL? {
        Glosbe.url(for: article?.word ?? ref.word, from: ref.language, to: target)
    }

    private func load() async {
        guard let dictionary = model.dictionary else { return }
        let ref = ref
        let loaded = await Task.detached(priority: .userInitiated) {
            try? dictionary.article(for: ref.word, in: ref.language)
        }.value
        article = loaded
        if let loaded, !loaded.isEmpty {
            model.visited(WordRef(language: ref.language, word: loaded.word))
        }
    }
}

/// One meaning: "miss (verb) · to feel the absence of", then its words in the other languages.
struct MeaningRow: View {
    let meaning: Meaning
    let from: Language

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            (Text(meaning.gloss.isEmpty ? meaning.english : meaning.gloss).font(.subheadline.weight(.medium))
                + Text("  \(meaning.english), \(meaning.partOfSpeech)").font(.caption).foregroundStyle(.secondary))
            ForEach(meaning.translations(from: from), id: \.0) { language, terms in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    LanguageBadge(language: language)
                    FlowLayout {
                        ForEach(terms.prefix(8)) { term in
                            TermChip(language: language, word: term.word, note: term.note)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// A numbered definition with its labels and examples.
struct SenseRow: View {
    let number: Int
    let sense: Sense

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(number).").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                if !sense.tags.isEmpty {
                    Text(sense.tags.joined(separator: ", ")).font(.caption.italic()).foregroundStyle(.secondary)
                }
                Text(sense.gloss)
                ForEach(sense.examples, id: \.self) { example in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(example.text).italic()
                        if let translation = example.translation {
                            Text(translation).foregroundStyle(.secondary)
                        }
                    }
                    .font(.subheadline)
                    .padding(.leading, 8)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(.quaternary).frame(width: 2)
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }
}
