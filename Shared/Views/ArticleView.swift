import MotsCore
import SwiftUI

/// A word's page: your notes, translations grouped by meaning, other translations, conjugation, then
/// Wiktionary's definitions.
struct ArticleView: View {
    @Environment(AppModel.self) private var model
    let ref: WordRef
    @State private var article: Article?
    @State private var failed = false
    @State private var showAllMeanings = false
    @State private var showHidden = false
    @State private var editingNotes = false
    @State private var glosbe: URL?
    @State private var showingConjugation = false

    /// Meanings shown before "Show all".
    private let firstMeanings = 6

    /// The word the page is about (after following a form to its base word).
    private var current: WordRef { WordRef(language: ref.language, word: article?.word ?? ref.word) }
    private var mine: UserEntry? { model.userEntry(for: current) }

    var body: some View {
        List {
            if failed {
                ContentUnavailableView(
                    "This page can’t be opened", systemImage: "exclamationmark.triangle",
                    description: Text("The dictionary couldn’t be read. Close Mots and open it again; if that doesn’t help, install it again.")
                )
                .listRowBackground(Color.clear)
            }
            if let article {
                header(article)
                yourNotes
                if article.isEmpty && mine == nil {
                    ContentUnavailableView {
                        Label("Not in the dictionary", systemImage: "book.closed")
                    } description: {
                        Text("Mots has nothing for “\(ref.word)” yet. Add your own translation, or look it up on Glosbe.")
                    } actions: {
                        Button("Add a translation") { editingNotes = true }
                        Button("Look it up on Glosbe") { glosbe = glosbeURL(to: Glosbe.defaultTarget(for: ref.language)) }
                    }
                    .buttonStyle(.borderless)  // otherwise a tap anywhere in the list row presses both
                    .listRowBackground(Color.clear)
                } else {
                    meanings(article)
                    otherTranslations(article)
                    conjugation(article)
                    definitions(article)
                    Section {
                        Button("Look it up on Glosbe", systemImage: "safari") {
                            glosbe = glosbeURL(to: Glosbe.defaultTarget(for: article.language))
                        }
                    } footer: {
                        if hiddenCount(article) > 0 {
                            Button(showHidden ? "Hide the \(hiddenCount(article)) you marked wrong" : "Show the \(hiddenCount(article)) you marked wrong") {
                                showHidden.toggle()
                            }
                            .font(.footnote)
                            .padding(.bottom, 6)
                        }
                        Text("Translations from Wiktionary (CC BY-SA) and Apertium (GPL). Touch and hold a translation to mark it wrong.")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(current.word)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .sheet(item: $glosbe) { SafariView(url: $0).ignoresSafeArea() }
        .sheet(isPresented: $editingNotes) { NotesEditor(ref: current) }
        .onDisappear { Speech.shared.stop() }
        .navigationDestination(isPresented: $showingConjugation) {
            if let conjugation = article?.conjugation { ConjugationView(conjugation: conjugation) }
        }
        .task(id: ref) { await load() }
    }

    // MARK: Sections

    @ViewBuilder private func header(_ article: Article) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(article.word).font(.largeTitle.weight(.bold))
                    LanguageBadge(language: article.language)
                    Spacer(minLength: 0)
                    if !Speech.shared.hasAccents(article.language) {
                        ListenButton(text: article.word, language: article.language, icon: "speaker.wave.2.fill")
                            .font(.title3)
                    }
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
                if Speech.shared.hasAccents(article.language) {
                    AccentButtons(text: article.word).padding(.vertical, 4)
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
                        Text("Also \(base.note ?? "a form") of \(Text(base.word).fontWeight(.semibold))")
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// Your note and translations, at the top: they're what you trust most.
    @ViewBuilder private var yourNotes: some View {
        if let mine {
            Section {
                if !mine.note.isEmpty {
                    Text(mine.note)
                }
                ForEach(Language.allCases.filter { !mine.translations(in: $0).isEmpty }) { language in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        LanguageBadge(language: language)
                        FlowLayout {
                            ForEach(mine.translations(in: language), id: \.self) { word in
                                TermChip(language: language, word: word, mine: true)
                            }
                        }
                    }
                }
            } header: {
                HStack {
                    Label("Yours", systemImage: "person.fill")
                    Spacer()
                    Button("Edit") { editingNotes = true }.font(.caption)
                }
            }
        }
    }

    @ViewBuilder private func meanings(_ article: Article) -> some View {
        if !article.meanings.isEmpty {
            let shown = showAllMeanings ? article.meanings : Array(article.meanings.prefix(firstMeanings))
            Section {
                ForEach(shown) { meaning in
                    MeaningRow(meaning: meaning, from: article.language, word: current, showHidden: showHidden)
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
        let languages = article.otherTranslations.keys.sorted().filter { language in
            article.otherTranslations[language]!.contains { showHidden || !(mine?.isHidden($0.word, in: language) ?? false) }
        }
        if !languages.isEmpty {
            Section {
                ForEach(languages) { language in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        LanguageBadge(language: language)
                        FlowLayout {
                            ForEach(article.otherTranslations[language]!.prefix(12)) { other in
                                if showHidden || !(mine?.isHidden(other.word, in: language) ?? false) {
                                    HideableChip(word: current, language: language, term: other.word, faded: other.sources.count < 2)
                                }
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

    @ViewBuilder private func conjugation(_ article: Article) -> some View {
        if let conjugation = article.conjugation {
            Section {
                Button { showingConjugation = true } label: {
                    HStack {
                        Label("Conjugation of \(conjugation.infinitive)", systemImage: "tablecells")
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder private func definitions(_ article: Article) -> some View {
        ForEach(article.entries) { entry in
            Section {
                ForEach(Array(entry.senses.enumerated()), id: \.offset) { index, sense in
                    SenseRow(number: index + 1, sense: sense, language: article.language)
                }
            } header: {
                Text(article.entries.count > 1 ? "\(entry.partOfSpeech) · \(entry.head?.components(separatedBy: "; ").first ?? entry.word)" : entry.partOfSpeech)
                    .lineLimit(2)
            }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if article.map({ !$0.isEmpty }) ?? false || mine != nil {
                Button(
                    model.isFavourite(current) ? "Remove from favourites" : "Add to favourites",
                    systemImage: model.isFavourite(current) ? "star.fill" : "star"
                ) { model.toggleFavourite(current) }
            }
            Menu("More", systemImage: "ellipsis") {
                Button(mine == nil ? "Add a note or translation" : "Edit your notes", systemImage: "square.and.pencil") {
                    editingNotes = true
                }
                Section("Glosbe") {
                    ForEach(Language.allCases.filter { $0 != ref.language }) { target in
                        Button("\(ref.language.short) → \(target.short) on Glosbe", systemImage: "safari") {
                            glosbe = glosbeURL(to: target)
                        }
                    }
                }
            }
        }
    }

    private func hiddenCount(_ article: Article) -> Int {
        guard let mine else { return 0 }
        let words = article.meanings.flatMap { m in m.words.flatMap { lang, terms in terms.map { (lang, $0.word) } } }
            + article.otherTranslations.flatMap { lang, others in others.map { (lang, $0.word) } }
        return Set(words.filter { mine.isHidden($0.1, in: $0.0) }.map { "\($0.0.code):\($0.1)" }).count
    }

    private func glosbeURL(to target: Language) -> URL? {
        Glosbe.url(for: current.word, from: ref.language, to: target)
    }

    private func load() async {
        let loaded = await model.article(for: ref)
        article = loaded
        failed = loaded == nil
        Speech.shared.prepare(ref.language)
        #if DEBUG
        // `-conjugate YES` with `-open ca:anar`: straight to the table, for simulator screenshots.
        if UserDefaults.standard.bool(forKey: "conjugate"), loaded?.conjugation != nil { showingConjugation = true }
        #endif
        if let loaded, !loaded.isEmpty || model.userEntry(for: ref) != nil {
            model.visited(WordRef(language: ref.language, word: loaded.word))
        }
    }
}

/// One meaning: "to feel the absence of  miss, verb", then its words in the other languages.
struct MeaningRow: View {
    @Environment(AppModel.self) private var model
    let meaning: Meaning
    let from: Language
    /// The word whose page this is (for hiding translations).
    let word: WordRef
    var showHidden = false

    var body: some View {
        let mine = model.userEntry(for: word)
        VStack(alignment: .leading, spacing: 8) {
            let gloss = Text(meaning.gloss.isEmpty ? meaning.english : meaning.gloss).font(.subheadline.weight(.medium))
            let source = Text("\(meaning.english), \(meaning.partOfSpeech)").font(.caption).foregroundStyle(.secondary)
            Text("\(gloss)  \(source)")
            ForEach(meaning.translations(from: from), id: \.0) { language, terms in
                let visible = terms.filter { showHidden || !(mine?.isHidden($0.word, in: language) ?? false) }
                if !visible.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        LanguageBadge(language: language)
                        FlowLayout {
                            ForEach(visible.prefix(8)) { term in
                                HideableChip(word: word, language: language, term: term.word, note: term.note)
                            }
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// A translation chip whose menu (touch and hold) marks it wrong, or right again.
struct HideableChip: View {
    @Environment(AppModel.self) private var model
    let word: WordRef
    let language: Language
    let term: String
    var note: String? = nil
    var faded = false

    var body: some View {
        let hidden = model.userEntry(for: word)?.isHidden(term, in: language) ?? false
        TermChip(language: language, word: term, note: note, faded: faded || hidden, struck: hidden)
            .contextMenu {
                Button("Open \(term)", systemImage: "arrow.up.right") { model.open(WordRef(language: language, word: term)) }
                Button("Listen", systemImage: "speaker.wave.2") { Speech.shared.say(term, in: language) }
                if hidden {
                    Button("Show again", systemImage: "eye") {
                        model.updateNotes { $0.setHidden(false, term, in: language, for: word.word, in: word.language) }
                    }
                } else {
                    Button("Mark as wrong", systemImage: "eye.slash", role: .destructive) {
                        model.updateNotes { $0.setHidden(true, term, in: language, for: word.word, in: word.language) }
                    }
                }
            }
    }
}

/// A numbered definition with its labels and examples.
struct SenseRow: View {
    let number: Int
    let sense: Sense
    /// The examples' language, for reading them aloud.
    let language: Language

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(number).").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                if !sense.tags.isEmpty {
                    Text(sense.tags.joined(separator: ", ")).font(.caption.italic()).foregroundStyle(.secondary)
                }
                Text(sense.gloss)
                ForEach(sense.examples, id: \.self) { example in
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(example.text).italic()
                            if let translation = example.translation {
                                Text(translation).foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 4)
                        ListenButton(text: example.text, language: language)
                            .foregroundStyle(.secondary)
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
