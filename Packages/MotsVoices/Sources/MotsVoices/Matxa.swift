import CMatxa
import Foundation
import MotsCore

/// Matxa (Projecte Aina, Barcelona Supercomputing Center): neural Catalan voices in four accents, run on the
/// device. Free for non-commercial use: https://huggingface.co/projecte-aina/matxa-tts-cat-multiaccent
public actor Matxa {
    public struct Failure: Error { public let reason: String }

    public static let sampleRate = 22050

    private let model: URL
    private var session: OpaquePointer?

    public init(model: URL) { self.model = model }

    isolated deinit { matxa_close(session) }

    /// Loads the model ahead of the first word.
    public func load() throws { _ = try opened() }

    /// Lets go of the model's memory; the next word loads it again.
    public func unload() {
        matxa_close(session)
        session = nil
    }

    /// The IPA the voice reads, by espeak-ng's rules.
    public func ipa(_ text: String, accent: Accent) throws -> String {
        guard let ipa = Phonemes.ipa(text, accent: accent) else { throw Failure(reason: "espeak-ng failed") }
        return ipa
    }

    /// The text as a WAV file. `pace` above 1 is slower.
    public func speak(_ text: String, accent: Accent, gender: VoiceGender, pace: Float = 1) throws -> Data {
        let ids = Phonemes.ids(try ipa(text, accent: accent))
        guard ids.count > 1 else { throw Failure(reason: "nothing to say") }
        let session = try opened()
        var samples: UnsafeMutablePointer<Float>?
        var error = [CChar](repeating: 0, count: 512)
        let count = matxa_speak(session, ids, ids.count, accent.speaker(gender), 0.2, pace, &samples, &error, error.count)
        guard count > 0, let samples else { throw Failure(reason: Self.text(error)) }
        defer { free(samples) }
        return Self.wav(UnsafeBufferPointer(start: samples, count: count))
    }

    private func opened() throws -> OpaquePointer {
        if let session { return session }
        var error = [CChar](repeating: 0, count: 512)
        guard let new = matxa_open(model.path, 4, &error, error.count) else { throw Failure(reason: Self.text(error)) }
        session = new
        return new
    }

    private static func text(_ c: [CChar]) -> String {
        String(decoding: c.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
    }

    /// 16-bit mono WAV.
    private static func wav(_ samples: UnsafeBufferPointer<Float>) -> Data {
        var data = Data(capacity: 44 + samples.count * 2)
        func put<T: FixedWidthInteger>(_ n: T) { withUnsafeBytes(of: n.littleEndian) { data.append(contentsOf: $0) } }
        let bytes = UInt32(samples.count * 2), rate = UInt32(sampleRate)
        data.append(contentsOf: "RIFF".utf8); put(36 + bytes); data.append(contentsOf: "WAVEfmt ".utf8)
        put(UInt32(16)); put(UInt16(1)); put(UInt16(1)); put(rate); put(rate * 2); put(UInt16(2)); put(UInt16(16))
        data.append(contentsOf: "data".utf8); put(bytes)
        for s in samples { put(Int16((max(-1, min(1, s)) * 32767).rounded())) }
        return data
    }
}
