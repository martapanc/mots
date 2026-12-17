import AVFoundation
import MotsCore

/// Reads words aloud with the system voice for their language (Catalan: ca-ES, Spanish: es-ES…), as Practica
/// does. Nothing is downloaded or stored: iOS provides the voices (Settings › Accessibility › Spoken Content ›
/// Voices adds better ones).
@MainActor
final class Speech {
    static let shared = Speech()
    private let synth = AVSpeechSynthesizer()

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
    }

    func say(_ text: String, in language: Language, rate: Float = 0.45) {
        synth.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language.voice)
        utterance.rate = rate
        synth.speak(utterance)
    }

    func stop() { synth.stopSpeaking(at: .immediate) }
}
