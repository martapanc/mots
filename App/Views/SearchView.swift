import MotsCore
import SwiftUI

/// The home screen: search as you type, with favourites and recent words while the field is empty.
struct SearchView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var scope: Language? = nil
    @State private var hits: [SearchHit] = []
    @State private var showingAbout = false

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.path) {
            List {
                if let error = model.loadError {
                    ContentUnavailableView("Dictionary unavailable", systemImage: "exclamationmark.triangle", description: Text(error))
                } else if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    home
                } else if hits.isEmpty {
                    noResults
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
            .searchable(text: $query, prompt: "Search in any language")
            .searchScopes($scope, activation: .onSearchPresentation) {
                Text("All").tag(Language?.none)
                ForEach(Language.allCases) { Text($0.short).tag(Language?.some($0)) }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .task(id: "\(query)|\(scope?.code ?? "")") { await search() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("About", systemImage: "info.circle") { showingAbout = true }
                }
            }
            .sheet(isPresented: $showingAbout) { AboutView() }
            #if DEBUG
            .onAppear {
                if let q = UserDefaults.standard.string(forKey: "query"), query.isEmpty { query = q }
            }
            #endif
        }
    }

    @ViewBuilder private var home: some View {
        if model.favourites.isEmpty && model.history.isEmpty {
            ContentUnavailableView(
                "Català · italiano · español · English",
                systemImage: "character.book.closed",
                description: Text("Type a word in any of the four languages.")
            )
            .listRowBackground(Color.clear)
        }
        if !model.favourites.isEmpty {
            Section("Favourites") {
                ForEach(model.favourites) { WordRow(ref: $0) }
                    .onDelete { model.removeFromFavourites(at: $0) }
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
            Text("Try another spelling, or look it up on Glosbe.")
        } actions: {
            if let url = Glosbe.url(for: word, from: from, to: Glosbe.defaultTarget(for: from)) {
                Link("Search Glosbe", destination: url)
            }
        }
        .listRowBackground(Color.clear)
    }

    private func search() async {
        guard let dictionary = model.dictionary else { return }
        let text = query, scope = scope, preferred = model.preferred
        // A short pause, so fast typing doesn't run a query per letter.
        try? await Task.sleep(for: .milliseconds(60))
        guard !Task.isCancelled else { return }
        let found = await Task.detached(priority: .userInitiated) {
            (try? dictionary.search(text, in: scope, preferred: preferred)) ?? []
        }.value
        if !Task.isCancelled { hits = found }
    }
}

/// A search result: the word, its language, and a short gloss or the grammar of a form.
struct HitRow: View {
    let hit: SearchHit

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            LanguageBadge(language: hit.language)
            VStack(alignment: .leading, spacing: 2) {
                if let lemma = hit.lemma {
                    (Text(hit.word).fontWeight(.semibold) + Text("  → \(lemma)").foregroundStyle(.secondary))
                } else {
                    Text(hit.word).fontWeight(.semibold)
                }
                if let note = hit.note, !note.isEmpty {
                    Text(note).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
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
