import MotsCore
import SwiftUI

/// The home screen: search as you type, with favourites and recent words while the field is empty.
struct SearchView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var scope: Language? = nil
    @State private var hits: [SearchHit] = []
    @State private var showingAbout = false
    @State private var showingPractica = false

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
            .searchScopes($scope, activation: .onTextEntry) {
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
            .sheet(isPresented: $showingPractica) { PracticaExportView() }
            #if DEBUG
            .onAppear {
                if let q = UserDefaults.standard.string(forKey: "query"), query.isEmpty { query = q }
                if UserDefaults.standard.bool(forKey: "practica") { showingPractica = true }
            }
            #endif
        }
    }

    @ViewBuilder private var home: some View {
        if model.favourites.isEmpty && model.history.isEmpty {
            ContentUnavailableView(
                "Català · italiano · español · français · English",
                systemImage: "character.book.closed",
                description: Text("Type a word in any of the five languages.")
            )
            .listRowBackground(Color.clear)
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
        .listRowBackground(Color.clear)
    }

    private func search() async {
        // A short pause, so fast typing doesn't run a query per letter.
        try? await Task.sleep(for: .milliseconds(60))
        guard !Task.isCancelled else { return }
        let found = await model.search(query, in: scope)
        if !Task.isCancelled { hits = found }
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
