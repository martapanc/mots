import MotsCore
import SwiftUI

/// The speaker button. For Catalan, touch and hold to hear another accent or to choose the button's own.
struct ListenButton: View {
    let text: String
    let language: Language
    var icon = "speaker.wave.2"
    @State private var accent = Speech.shared.accent
    @State private var gender = Speech.shared.gender

    var body: some View {
        Group {
            if Speech.shared.hasAccents(language) {
                Menu {
                    Section("Listen in") {
                        ForEach(Accent.allCases) { accent in
                            Button(accent.name, systemImage: "speaker.wave.2") { Speech.shared.say(text, in: language, accent: accent) }
                        }
                    }
                    Section("Speaker button") {
                        Picker("Accent", systemImage: "globe.europe.africa", selection: $accent) {
                            ForEach(Accent.allCases) { Text($0.name).tag($0) }
                        }
                        .pickerStyle(.menu)
                        Picker("Voice", systemImage: "person.wave.2", selection: $gender) {
                            ForEach(VoiceGender.allCases) { Text($0.name).tag($0) }
                        }
                        .pickerStyle(.menu)
                    }
                } label: {
                    Label("Listen", systemImage: icon)
                } primaryAction: {
                    Speech.shared.say(text, in: language)
                }
                .menuOrder(.fixed)
                .accessibilityHint("Touch and hold for other accents")
                .onChange(of: accent) { Speech.shared.accent = accent }
                .onChange(of: gender) { Speech.shared.gender = gender }
                // Another button may have changed them.
                .onAppear { accent = Speech.shared.accent; gender = Speech.shared.gender }
            } else {
                Button("Listen", systemImage: icon) { Speech.shared.say(text, in: language) }
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }
}
