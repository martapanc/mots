import MotsCore
import SwiftUI

/// Sends favourites to Practica as a word list: one word per line, its translations after a tab. The share
/// sheet's "Add to Practica" opens Practica's importer, where you pick the deck.
struct PracticaExportView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var learning: Language = .catalan
    @State private var meanings: Language = .italian
    @State private var rows: [(word: String, translations: [String])] = []
    @State private var loading = false

    /// Practica's cards have glosses in these languages.
    private let glossLanguages: [Language] = [.italian, .english, .spanish]

    private var learningOptions: [Language] {
        Language.allCases.filter { lang in model.favourites.contains { $0.language == lang } }
    }

    var body: some View {
        NavigationStack {
            Form {
                if learningOptions.isEmpty {
                    ContentUnavailableView(
                        "No favourites yet",
                        systemImage: "star",
                        description: Text("Tap the star on a word's page to add it to your favourites, then send them to Practica from here.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                Section {
                    LabeledContent("Learning") {
                        Picker("Learning", selection: $learning) {
                            ForEach(learningOptions) { Text($0.short).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: 220)
                    }
                    LabeledContent("Meanings in") {
                        Picker("Meanings in", selection: $meanings) {
                            ForEach(glossLanguages.filter { $0 != learning }) { Text($0.short).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: 220)
                    }
                } footer: {
                    Text("Your favourites in \(learning.name), with up to three translations in \(meanings.name) (yours first).")
                }
                Section {
                    if rows.isEmpty && !loading {
                        Text("None of these words has a translation in \(meanings.name) yet.").foregroundStyle(.secondary)
                    }
                    ForEach(rows, id: \.word) { row in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.word).fontWeight(.semibold)
                            Text(row.translations.isEmpty ? "no translation: left out" : row.translations.joined(separator: " / "))
                                .font(.subheadline)
                                .foregroundStyle(row.translations.isEmpty ? .tertiary : .secondary)
                        }
                    }
                } header: {
                    Text("\(rows.filter { !$0.translations.isEmpty }.count) words")
                }
                }
            }
            .navigationTitle("Send to Practica")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    ShareLink(item: PracticaExport.text(rows, from: learning, to: meanings), preview: SharePreview("Mots favourites (\(learning.short) → \(meanings.short))")) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                    .disabled(rows.allSatisfy { $0.translations.isEmpty })
                }
            }
            .task(id: "\(learning.code)|\(meanings.code)") { await build() }
            .onAppear {
                if let first = learningOptions.first, !learningOptions.contains(learning) { learning = first }
            }
            .onChange(of: learning) { _, new in
                if meanings == new { meanings = glossLanguages.first { $0 != new } ?? .italian }
            }
        }
    }

    private func build() async {
        loading = true
        var built: [(String, [String])] = []
        for ref in model.favourites where ref.language == learning {
            let article = await model.article(for: ref)
            let words = article?.topTranslations(to: meanings, notes: model.userEntry(for: ref))
                ?? model.userEntry(for: ref)?.translations(in: meanings) ?? []
            built.append((ref.word, words))
        }
        rows = built.map { (word: $0.0, translations: $0.1) }
        loading = false
    }
}
