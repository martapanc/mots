import MotsCore
import SwiftUI

/// A verb's conjugation: participles, then each tense with its six persons.
struct ConjugationView: View {
    let conjugation: Conjugation
    /// The persons' column grows with the text size.
    @ScaledMetric(relativeTo: .subheadline) private var personWidth = 130

    var body: some View {
        List {
            Section {
                LabeledContent("Infinitiu", value: conjugation.infinitive)
                if let gerund = conjugation.gerund {
                    LabeledContent("Gerundi", value: gerund)
                }
                let participles = conjugation.participles.filter { !$0.isEmpty }
                if !participles.isEmpty {
                    LabeledContent("Participi", value: participles.joined(separator: ", "))
                }
            }
            ForEach(conjugation.tenses) { tense in
                Section {
                    ForEach(0..<6, id: \.self) { slot in
                        let forms = tense.forms[slot]
                        if !forms.isEmpty {
                            HStack(alignment: .firstTextBaseline) {
                                Text(conjugation.persons[slot])
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .frame(width: personWidth, alignment: .leading)
                                Text(forms.joined(separator: " / "))
                                    .fontWeight(.medium)
                                    .textSelection(.enabled)
                                Spacer(minLength: 4)
                                ListenButton(text: forms.joined(separator: ", "), language: conjugation.language)
                                .foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text(tense.mood == tense.name ? tense.name : "\(tense.mood) · \(tense.name)")
                }
            }
        }
        .navigationTitle(conjugation.infinitive)
        .navigationBarTitleDisplayMode(.inline)
    }
}
