import MotsCore
import SwiftUI

/// Where the words come from, and their licences.
struct AboutView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Mots is a Catalan, Italian, Spanish, French and English dictionary that works offline. Translations are grouped by meaning, so you can see which word fits which sense.")
                }
                Section("Sources") {
                    source(
                        "Wiktionary",
                        "Definitions, examples, word forms and translation tables, extracted by kaikki.org (wiktextract). Licence: CC BY-SA 4.0.",
                        "https://kaikki.org"
                    )
                    source(
                        "Apertium",
                        "Bilingual word lists (Catalan–Italian, Spanish–Catalan, French–Catalan, English–Catalan and others), shown as “Other translations”. Licence: GPL.",
                        "https://www.apertium.org"
                    )
                    source(
                        "Glosbe",
                        "Opened in the app when you tap “Look it up on Glosbe”. Nothing is copied from it.",
                        "https://glosbe.com"
                    )
                }
                if let built = (try? model.dictionary?.info())?["built"] {
                    Section {
                        LabeledContent("Dictionary built", value: built)
                    }
                }
            }
            .navigationTitle("About Mots")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func source(_ name: String, _ text: String, _ link: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Link(name, destination: URL(string: link)!).font(.headline)
            Text(text).font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
