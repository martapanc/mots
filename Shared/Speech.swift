import AVFoundation
import MotsCore

/// Voices for Catalan in its four accents: a text as a WAV file.
protocol CatalanVoices: Sendable {
    func load() async throws
    func speak(_ text: String, accent: Accent, gender: VoiceGender) async throws -> Data
}

/// Reads words aloud. Catalan uses the Matxa voices, the same as Practica, when the app provides them (`catalan`);
/// the share extension doesn't, since the model needs more memory than an extension gets. Everything else uses the
/// system voice for the language (Settings › Accessibility › Spoken Content › Voices adds better ones).
@MainActor
final class Speech: NSObject {
    static let shared = Speech()
    private let synth = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    private var speaking: Task<Void, Never>?
    /// Recordings already made, so that hearing a word again or comparing accents is immediate.
    private let made = NSCache<NSString, NSData>()

    var catalan: (any CatalanVoices)?

    private override init() {
        super.init()
        synth.delegate = self
        made.totalCostLimit = 20_000_000
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
    }

    /// True when the language can be heard in several accents.
    func hasAccents(_ language: Language) -> Bool { language == .catalan && catalan != nil }

    /// Where the choices are saved (`@AppStorage` in the views): the accents with a button on a word's page, and the
    /// accent and the voice of the speaker buttons.
    static let accentsKey = "catalanAccents", accentKey = "catalanAccent", genderKey = "catalanVoice"

    private var accent: Accent { SharedStore.defaults.string(forKey: Self.accentKey).flatMap(Accent.init) ?? .central }
    private var gender: VoiceGender { SharedStore.defaults.string(forKey: Self.genderKey).flatMap(VoiceGender.init) ?? .woman }

    /// Loads the Catalan voices ahead of the first tap.
    func prepare(_ language: Language) {
        guard language == .catalan, let catalan else { return }
        Task { try? await catalan.load() }
    }

    func say(_ text: String, in language: Language, accent: Accent? = nil) {
        halt()
        guard language == .catalan, let catalan else { return saySystem(text, in: language) }
        let accent = accent ?? self.accent, gender = gender
        speaking = Task {
            do {
                let wav = try await recording(of: text, accent: accent, gender: gender, from: catalan)
                guard !Task.isCancelled else { return }
                let player = try AVAudioPlayer(data: wav)
                player.delegate = self
                self.player = player
                player.play()
            } catch {
                if !Task.isCancelled { saySystem(text, in: language) }
            }
        }
    }

    func stop() {
        halt()
        release()
    }

    private func halt() {
        speaking?.cancel()
        player?.stop()
        synth.stopSpeaking(at: .immediate)
    }

    /// Music and podcasts are turned down while a word is said: once it's over, they get their volume back.
    private func release() {
        guard player?.isPlaying != true, !synth.isSpeaking else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func recording(of text: String, accent: Accent, gender: VoiceGender, from voices: any CatalanVoices) async throws -> Data {
        let key = "\(accent.rawValue)/\(gender.rawValue)/\(text)" as NSString
        if let data = made.object(forKey: key) { return data as Data }
        let data = try await voices.speak(text, accent: accent, gender: gender)
        made.setObject(data as NSData, forKey: key, cost: data.count)
        return data
    }

    private func saySystem(_ text: String, in language: Language) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language.voice)
        utterance.rate = 0.45
        synth.speak(utterance)
    }
}

extension Speech: AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.release() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.release() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.release() }
    }
}
