import MotsCore
import SwiftUI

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
