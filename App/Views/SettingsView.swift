import MotsCore
import SwiftUI

/// The Catalan accents and voice, and the way to About.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Speech.accentsKey, store: SharedStore.defaults) private var choice = AccentChoice.standard

    var body: some View {
        NavigationStack {
            Form {
                if Speech.shared.hasAccents(.catalan) {
                    Section {
                        ForEach(Accent.allCases) { accent in
                            Toggle(accent.name, isOn: Binding { choice.contains(accent) } set: { choice.set(accent, $0) })
                                .disabled(choice.accents == [accent])
                        }
                    } header: {
                        Text("Catalan accents")
                    } footer: {
                        Text("Each one gets its own button on a Catalan word’s page. Keep at least one.")
                    }
                    Section {
                        SpeakerPickers()
                    } header: {
                        Text("Catalan speaker buttons")
                    } footer: {
                        Text("The accent is for examples, verb forms and translations. The voice is for all of Catalan.")
                    }
                }
                Section {
                    NavigationLink { AboutView() } label: { Label("About Mots", systemImage: "info.circle") }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
