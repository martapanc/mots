import MotsCore
import SwiftUI

/// Where the words come from, and their licences.
struct AboutView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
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
            Section("Catalan voices") {
                source(
                    "Matxa",
                    "Central, North-western, Valencian and Balearic voices by Projecte Aina (Barcelona Supercomputing Center), run on your phone. Licence: CC BY-NC 4.0, non-commercial use only.",
                    "https://huggingface.co/projecte-aina/matxa-tts-cat-multiaccent"
                )
                source(
                    "eSpeak NG",
                    "Turns Catalan text into the sounds of each accent. Licence: GPL 3.",
                    "https://github.com/espeak-ng/espeak-ng"
                )
                source("ONNX Runtime", "Runs the voices. Licence: MIT.", "https://onnxruntime.ai")
            }
            Section("Licences") {
                Link("CC BY-SA 4.0", destination: URL(string: "https://creativecommons.org/licenses/by-sa/4.0/")!)
                Link("CC BY-NC 4.0", destination: URL(string: "https://creativecommons.org/licenses/by-nc/4.0/")!)
                Link("GNU GPL 3", destination: URL(string: "https://www.gnu.org/licenses/gpl-3.0.html")!)
            }
            Section {
                LabeledContent("Version", value: version)
                if let built = (try? model.dictionary?.info())?["built"] {
                    LabeledContent("Dictionary built", value: built)
                }
            }
        }
        .navigationTitle("About Mots")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }

    private func source(_ name: String, _ text: String, _ link: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Link(name, destination: URL(string: link)!).font(.headline)
            Text(text).font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
