import Foundation
import MotsCore
import Testing
@testable import MotsVoices

/// What Practica's server/matxa.ts gives for the same text (espeak-ng 1.52.0's command line).
struct Expected: Decodable, Sendable { let text: String; let accent: String; let ipa: String }

@Suite(.serialized) struct MotsVoicesTests {
    /// data/voices/matxa.onnx, which tools/voices.sh installs.
    static let model = URL(filePath: #filePath).deletingLastPathComponent()
        .appending(path: "../../../../data/voices/matxa.onnx").standardizedFileURL
    static let installed = FileManager.default.fileExists(atPath: model.path)
    static let matxa = Matxa(model: model)

    /// A file of `Expected` compares many more texts: PHONEMES=file.json swift test.
    @Test func phonemesMatchPractica() async throws {
        let url = ProcessInfo.processInfo.environment["PHONEMES"].map { URL(filePath: $0) }
            ?? URL(filePath: #filePath).deletingLastPathComponent().appending(path: "phonemes.json")
        let expected = try JSONDecoder().decode([Expected].self, from: Data(contentsOf: url))
        #expect(!expected.isEmpty)
        for e in expected {
            let ipa = try await Self.matxa.ipa(e.text, accent: #require(Accent(rawValue: e.accent)))
            #expect(ipa == e.ipa, "\(e.text), \(e.accent)")
        }
    }

    @Test func symbolNumbers() {
        #expect(Phonemes.ids("a") == [0, 43, 0])
        #expect(Phonemes.ids("ˈə") == [0, 156, 0, 83, 0])
        #expect(Phonemes.ids("") == [0])
    }

    @Test(.enabled(if: installed), arguments: Accent.allCases, VoiceGender.allCases)
    func speaks(accent: Accent, gender: VoiceGender) async throws {
        let wav = try await Self.matxa.speak("enyorar", accent: accent, gender: gender)
        let samples = wav.dropFirst(44).withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
        let seconds = Double(samples.count) / Double(Matxa.sampleRate)
        #expect((0.4...2).contains(seconds))
        #expect(samples.map { abs(Int($0)) }.max()! > 3000)
    }

    /// On its own, the model says these in 0.2 to 0.3 s and swallows sounds.
    @Test(.enabled(if: installed), arguments: Accent.allCases, ["lladre", "dona", "llevar-se"])
    func shortWordsAreNotRushed(accent: Accent, word: String) async throws {
        for gender in VoiceGender.allCases {
            let wav = try await Self.matxa.speak(word, accent: accent, gender: gender)
            let samples = wav.dropFirst(44).withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
            let first = try #require(samples.firstIndex { abs(Int($0)) > 650 }), last = samples.lastIndex { abs(Int($0)) > 650 }!
            #expect(Double(last - first) / Double(Matxa.sampleRate) > 0.36, "\(word), \(accent), \(gender)")
            #expect(first < Matxa.sampleRate / 5, "starts at once")
        }
    }

    @Test(.enabled(if: installed)) func loadsAgainAfterUnloading() async throws {
        await Self.matxa.unload()
        #expect(try await Self.matxa.speak("llet", accent: .valencian, gender: .woman).count > 44)
    }

    @Test func missingModelFails() async {
        await #expect(throws: Matxa.Failure.self) {
            try await Matxa(model: URL(filePath: "/nowhere.onnx")).speak("llet", accent: .central, gender: .man)
        }
    }

    @Test func nothingToSay() async {
        await #expect(throws: Matxa.Failure.self) { try await Self.matxa.speak("  ", accent: .central, gender: .man) }
    }
}
