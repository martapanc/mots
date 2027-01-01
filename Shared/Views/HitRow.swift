import MotsCore
import SwiftUI

/// A search result: the word, its language, and a short gloss or the grammar of a form.
struct HitRow: View {
    @Environment(AppModel.self) private var model
    let hit: SearchHit

    var body: some View {
        let mine = hit.lemma == nil && model.userEntry(for: WordRef(language: hit.language, word: hit.word)) != nil
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            LanguageBadge(language: hit.language)
            VStack(alignment: .leading, spacing: 2) {
                if let lemma = hit.lemma {
                    Text("\(Text(hit.word).fontWeight(.semibold))  \(Text("→ \(lemma)").foregroundStyle(.secondary))")
                } else {
                    HStack(spacing: 5) {
                        Text(hit.word).fontWeight(.semibold)
                        if mine {
                            Image(systemName: "person.fill")
                                .font(.caption2)
                                .foregroundStyle(hit.language.tint)
                                .accessibilityLabel("Your word")
                        }
                    }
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
