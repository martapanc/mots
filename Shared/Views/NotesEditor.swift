import MotsCore
import SwiftUI

/// Edit your note, your translations and the translations you marked wrong, for one word.
struct NotesEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let ref: WordRef

    @State private var note = ""
    @State private var drafts: [Language: String] = [:]
    @State private var loaded = false

    private var entry: UserEntry? { model.userEntry(for: ref) }
    private var targets: [Language] { Language.allCases.filter { $0 != ref.language } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("A note, an example, where you heard it…", text: $note, axis: .vertical)
                        .lineLimit(3...8)
                } header: {
                    Text("Note")
                }
                ForEach(targets) { language in
                    Section {
                        ForEach(entry?.translations(in: language) ?? [], id: \.self) { word in
                            Text(word)
                        }
                        .onDelete { offsets in
                            let words = entry?.translations(in: language) ?? []
                            model.updateNotes { notes in
                                for i in offsets { notes.removeTranslation(words[i], in: language, for: ref.word, in: ref.language) }
                            }
                        }
                        HStack {
                            TextField("Add a translation", text: binding(for: language))
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .onSubmit { add(language) }
                            Button("Add", systemImage: "plus.circle.fill") { add(language) }
                                .labelStyle(.iconOnly)
                                .disabled((drafts[language] ?? "").trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    } header: {
                        HStack(spacing: 6) {
                            LanguageBadge(language: language)
                            Text(language.name)
                        }
                    }
                }
                let hidden = targets.flatMap { language in (entry?.hidden[language.code] ?? []).map { HiddenWord(language: language, word: $0) } }
                if !hidden.isEmpty {
                    Section {
                        ForEach(hidden) { item in
                            let language = item.language, word = item.word
                            HStack {
                                LanguageBadge(language: language)
                                Text(word).strikethrough()
                                Spacer()
                                Button("Show again") {
                                    model.updateNotes { $0.setHidden(false, word, in: language, for: ref.word, in: ref.language) }
                                }
                                .font(.callout)
                            }
                        }
                    } header: {
                        Text("Marked wrong")
                    }
                }
            }
            .navigationTitle(ref.word)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { save(); dismiss() }
                }
            }
            .onAppear {
                guard !loaded else { return }
                note = entry?.note ?? ""
                loaded = true
            }
            .onDisappear(perform: save)
        }
    }

    private func binding(for language: Language) -> Binding<String> {
        Binding { drafts[language] ?? "" } set: { drafts[language] = $0 }
    }

    private func add(_ language: Language) {
        let word = (drafts[language] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return }
        model.updateNotes { $0.addTranslation(word, in: language, for: ref.word, in: ref.language) }
        drafts[language] = ""
    }

    private func save() {
        if note != (entry?.note ?? "") {
            model.updateNotes { $0.setNote(note.trimmingCharacters(in: .whitespacesAndNewlines), for: ref.word, in: ref.language) }
        }
    }
}

private struct HiddenWord: Identifiable {
    var language: Language
    var word: String
    var id: String { "\(language.code):\(word)" }
}
