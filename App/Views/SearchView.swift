import MotsCore
import SwiftUI

/// The home screen: search as you type, with favourites and recent words while the field is empty.
struct SearchView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var query = ""
    @State private var scope: Language? = nil
    @State private var hits: [SearchHit] = []
    /// The search `hits` belongs to: "No results" waits for the one being typed.
    @State private var searched = ""
    @State private var showingSettings = false
    @State private var showingPractica = false
    @State private var wordOfTheDay: WidgetSnapshot.Word?
    @FocusState private var searchFocused: Bool

    /// Shown while there's no history yet: one tap to see what the dictionary does.
    private let tryWords: [WordRef] = [
        WordRef(language: .catalan, word: "enyorar"), WordRef(language: .catalan, word: "tafaner"),
        WordRef(language: .catalan, word: "vaig"), WordRef(language: .italian, word: "fatto"),
        WordRef(language: .spanish, word: "madrugar"), WordRef(language: .french, word: "manquer"),
    ]

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.path) {
            List {
                if let error = model.loadError {
                    ContentUnavailableView("Dictionary unavailable", systemImage: "exclamationmark.triangle", description: Text(error))
                } else if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    home
                } else if hits.isEmpty {
                    if searched == searchKey { noResults }
                } else {
                    ForEach(hits) { hit in
                        Button { model.open(WordRef(language: hit.language, word: hit.target)) } label: {
                            HitRow(hit: hit)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle("Mots")
            .navigationDestination(for: WordRef.self) { ArticleView(ref: $0) }
            .searchable(text: $query, prompt: scope.map { "Search in \($0.name)" } ?? "Search in any language")
            .searchFocused($searchFocused)
            .searchScopes($scope, activation: .onTextEntry) {
                Text("All").tag(Language?.none)
                ForEach(Language.allCases) { Text($0.short).tag(Language?.some($0)) }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .task(id: searchKey) { await search() }
            // The app often stays in memory for days: the word is chosen again whenever it comes back on screen,
            // at midnight, and when the list changes.
            .onChange(of: scenePhase, initial: true) { _, phase in
                if phase == .active { refreshWordOfTheDay() }
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
                refreshWordOfTheDay()
            }
            .onReceive(NotificationCenter.default.publisher(for: .motsSnapshotWritten)) { _ in refreshWordOfTheDay() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "gearshape") { showingSettings = true }
                }
            }
            .sheet(isPresented: $showingSettings) { SettingsView() }
            .sheet(isPresented: $showingPractica) { PracticaExportView() }
            .notesAlert(model)
            #if DEBUG
            .onAppear {
                if let q = UserDefaults.standard.string(forKey: "query"), query.isEmpty { query = q }
                if UserDefaults.standard.bool(forKey: "practica") { showingPractica = true }
            }
            #endif
        }
    }

    @ViewBuilder private var home: some View {
        Section {
            LanguageChips(selected: scope) { language in
                scope = scope == language ? nil : language
                searchFocused = true
            }
        } footer: {
            Text(scope.map { "Searching in \($0.name) only. Tap it again for all five." }
                ?? "Type a word in any of the five languages, or pick one to search in.")
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
        if let word = wordOfTheDay {
            Section("Word of the day") {
                Button { model.open(WordRef(language: word.language, word: word.word)) } label: {
                    WordOfTheDayCard(word: word)
                }
                .buttonStyle(.plain)
            }
        }
        if model.history.isEmpty {
            Section("Try") {
                FlowLayout {
                    ForEach(tryWords) { ref in
                        TermChip(language: ref.language, word: ref.word)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        if !model.favourites.isEmpty {
            Section {
                ForEach(model.favourites) { WordRow(ref: $0) }
                    .onDelete { model.removeFromFavourites(at: $0) }
            } header: {
                HStack {
                    Text("Favourites")
                    Spacer()
                    Button("Send to Practica", systemImage: "rectangle.stack.badge.plus") { showingPractica = true }
                        .labelStyle(.titleAndIcon)
                        .font(.caption)
                }
            }
        }
        if !model.history.isEmpty {
            Section {
                ForEach(model.history.prefix(30)) { WordRow(ref: $0) }
                    .onDelete { model.removeFromHistory(at: $0) }
            } header: {
                HStack {
                    Text("Recent")
                    Spacer()
                    Button("Clear") { model.clearHistory() }.font(.caption)
                }
            }
        }
    }

    @ViewBuilder private var noResults: some View {
        let word = query.trimmingCharacters(in: .whitespaces)
        let from = scope ?? .catalan
        ContentUnavailableView {
            Label("No results for “\(word)”", systemImage: "magnifyingglass")
        } description: {
            Text("Try another spelling, add it as your own word, or look it up on Glosbe.")
        } actions: {
            Button("Add “\(word)” as your word") { model.open(WordRef(language: from, word: word)) }
            if let url = Glosbe.url(for: word, from: from, to: Glosbe.defaultTarget(for: from)) {
                Link("Search Glosbe", destination: url)
            }
        }
        .buttonStyle(.borderless)  // otherwise a tap anywhere in the list row presses both
        .listRowBackground(Color.clear)
    }

    private func refreshWordOfTheDay() {
        wordOfTheDay = WidgetSnapshot.load()?.word(for: .now)
    }

    private var searchKey: String { "\(query)|\(scope?.code ?? "")" }

    private func search() async {
        let key = searchKey
        // A short pause, so fast typing doesn't run a query per letter.
        try? await Task.sleep(for: .milliseconds(60))
        guard !Task.isCancelled else { return }
        let found = await model.search(query, in: scope)
        guard !Task.isCancelled else { return }
        hits = found
        searched = key
    }
}

/// The five languages, each a chip in its colour that wraps onto the next line (never cut off). Tapping one
/// searches in that language only.
struct LanguageChips: View {
    let selected: Language?
    var select: (Language) -> Void

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(Language.allCases) { language in
                let on = selected == language
                Button { select(language) } label: {
                    HStack(spacing: 6) {
                        Text(language.short).font(.caption.weight(.bold).monospaced())
                        Text(language.name).font(.subheadline.weight(.medium))
                    }
                    .foregroundStyle(on ? Color(.systemBackground) : language.tint)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(on ? language.tint : language.tint.opacity(0.13), in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Search in \(language.name)")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// Today's word (the widget's), with its translations.
struct WordOfTheDayCard: View {
    let word: WidgetSnapshot.Word

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(word.word).font(.title2.weight(.bold))
                LanguageBadge(language: word.language)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }
            ForEach(word.translations, id: \.language) { translation in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    LanguageBadge(language: translation.language)
                    Text(translation.words.joined(separator: ", ")).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
    }
}

/// A word in favourites or history.
struct WordRow: View {
    @Environment(AppModel.self) private var model
    let ref: WordRef

    var body: some View {
        Button { model.open(ref) } label: {
            HStack(spacing: 10) {
                LanguageBadge(language: ref.language)
                Text(ref.word)
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
