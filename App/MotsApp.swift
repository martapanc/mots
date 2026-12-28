import AVFoundation
import CoreSpotlight
import MotsCore
import MotsVoices
import SwiftUI

@main
struct MotsApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            SearchView()
                .onAppear { if Speech.shared.catalan == nil { Speech.shared.catalan = Matxa.bundled } }
                // The voices take a few hundred MB of memory: they are let go when the app isn't on screen.
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in unloadVoices() }
                .environment(model)
                .onAppear {
                    model.onChange = { [model] in Integrations.refresh(model) }
                    Integrations.refresh(model)
                    #if DEBUG
                    applyLaunchArguments()
                    #endif
                    openPendingLookup()
                }
                // Widget: mots://word/ca/enyorar.
                .onOpenURL { url in
                    if let ref = SharedStore.ref(from: url) { show(ref) }
                }
                // A Spotlight result.
                .onContinueUserActivity(CSSearchableItemActionType) { activity in
                    if let id = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String,
                       let ref = Integrations.ref(fromSpotlightID: id) { show(ref) }
                }
                .onReceive(NotificationCenter.default.publisher(for: .motsLookUp)) { _ in openPendingLookup() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        model.reloadShared()  // the share extension may have added to history or notes
                        openPendingLookup()
                    } else if phase == .background {
                        unloadVoices()
                    }
                }
        }
    }

    private func unloadVoices() {
        Task { await Matxa.bundled?.unload() }
    }

    /// Opens a word on its own, replacing whatever was open.
    private func show(_ ref: WordRef) {
        model.path = [ref]
    }

    /// A word from the "Look up a word" intent. Without a language, the best search match decides.
    private func openPendingLookup() {
        guard let pending = SharedStore.defaults.string(forKey: SharedStore.pendingLookupKey),
              let colon = pending.firstIndex(of: ":") else { return }
        SharedStore.defaults.removeObject(forKey: SharedStore.pendingLookupKey)
        let word = String(pending[pending.index(after: colon)...]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return }
        if let language = Language(rawValue: String(pending[..<colon])) {
            show(WordRef(language: language, word: word))
        } else {
            Task {
                let hit = await model.search(word, in: nil).first { fold($0.word) == fold(word) }
                show(WordRef(language: hit?.language ?? .catalan, word: hit?.target ?? word))
            }
        }
    }

    #if DEBUG
    /// For checking screens on the simulator without tapping: `-open ca:enyorar` (here), and `-query enyor`,
    /// `-practica YES` (SearchView), `-conjugate YES` (ArticleView). `-voices YES` prints the speech voices.
    private func applyLaunchArguments() {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "voices") {
            for language in Language.allCases {
                let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix(language.code) }
                print("VOICES \(language.code): default=\(AVSpeechSynthesisVoice(language: language.voice)?.name ?? "none") all=\(voices.map { "\($0.name) \($0.language)" })")
            }
        }
        // `-say enyorar`: makes the word in each accent, says it, and prints how long it took.
        if let text = defaults.string(forKey: "say") {
            Task {
                guard let matxa = Matxa.bundled else { return print("SAY no model") }
                let clock = ContinuousClock()
                do {
                    print("SAY load \(try await clock.measure { try await matxa.load() })")
                    for accent in Accent.allCases {
                        let start = clock.now
                        let wav = try await matxa.speak(text, accent: accent, gender: .woman)
                        let took = clock.now - start
                        let player = try AVAudioPlayer(data: wav)
                        print("SAY \(accent.rawValue) \(try await matxa.ipa(text, accent: accent)) \(player.duration)s in \(took) plays=\(player.play())")
                        try await Task.sleep(for: .seconds(player.duration + 0.3))
                    }
                } catch { print("SAY failed \(error)") }
            }
        }
        if let open = defaults.string(forKey: "open"), let colon = open.firstIndex(of: ":"),
           let language = Language(rawValue: String(open[..<colon])) {
            model.open(WordRef(language: language, word: String(open[open.index(after: colon)...])))
        }
    }
    #endif
}
