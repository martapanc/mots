import MotsCore
import SwiftUI

/// The speaker button. For Catalan, touch and hold to hear another accent or to choose the button's own.
struct ListenButton: View {
    let text: String
    let language: Language
    var icon = "speaker.wave.2"

    var body: some View {
        Group {
            if Speech.shared.hasAccents(language) {
                AccentMenu(text: text) {
                    Label("Listen", systemImage: icon)
                } primaryAction: {
                    Speech.shared.say(text, in: language)
                }
            } else {
                Button("Listen", systemImage: icon) { Speech.shared.say(text, in: language) }
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }
}

/// A button for each accent chosen in Settings, side by side to compare them.
struct AccentButtons: View {
    let text: String
    @AppStorage(Speech.accentsKey, store: SharedStore.defaults) private var choice = AccentChoice.standard

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(choice.accents) { accent in
                AccentMenu(text: text) {
                    Label(accent.name, systemImage: "speaker.wave.2.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.accentColor.opacity(0.12), in: .capsule)
                } primaryAction: {
                    Speech.shared.say(text, in: .catalan, accent: accent)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Listen, \(accent.name)")
            }
        }
    }
}

/// A button whose menu (touch and hold) says a Catalan text in any accent, and sets the speaker buttons' own.
private struct AccentMenu<Content: View>: View {
    let text: String
    @ViewBuilder let label: Content
    let primaryAction: () -> Void

    var body: some View {
        Menu {
            Section("Listen in") {
                ForEach(Accent.allCases) { accent in
                    Button(accent.name, systemImage: "speaker.wave.2") { Speech.shared.say(text, in: .catalan, accent: accent) }
                }
            }
            Section("Speaker button") {
                SpeakerPickers().pickerStyle(.menu)
            }
        } label: {
            label
        } primaryAction: {
            primaryAction()
        }
        .menuOrder(.fixed)
        .accessibilityHint("Touch and hold for other accents")
    }
}

/// The accent and the voice of the speaker buttons, here and in Settings.
struct SpeakerPickers: View {
    @AppStorage(Speech.accentKey, store: SharedStore.defaults) private var accent = Accent.central
    @AppStorage(Speech.genderKey, store: SharedStore.defaults) private var gender = VoiceGender.woman

    var body: some View {
        Picker("Accent", systemImage: "globe.europe.africa", selection: $accent) {
            ForEach(Accent.allCases) { Text($0.name).tag($0) }
        }
        Picker("Voice", systemImage: "person.wave.2", selection: $gender) {
            ForEach(VoiceGender.allCases) { Text($0.name).tag($0) }
        }
    }
}
