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

    /// The text as a WAV file.
    ///
    /// The model learnt from whole sentences and rushes a word on its own until sounds disappear (*lladre* sounded like
    /// "lla"). So every text goes between full stops, which it reads as pauses, and short ones are said more slowly.
    public func speak(_ text: String, accent: Accent, gender: VoiceGender) throws -> Data {
        let ipa = try ipa(text, accent: accent)
        guard Phonemes.ids(ipa).count > 1 else { throw Failure(reason: "nothing to say") }
        let ids = Phonemes.ids(". \(ipa)" + (ipa.last.map(".!?…".contains) == true ? "" : " ."))
        let pace: Float = text.split(whereSeparator: \.isWhitespace).count <= 3 ? 1.35 : 1
        let session = try opened()
        var samples: UnsafeMutablePointer<Float>?
        var error = [CChar](repeating: 0, count: 512)
        let count = matxa_speak(session, ids, ids.count, accent.speaker(gender), 0.2, pace, &samples, &error, error.count)
        guard count > 0, let samples else { throw Failure(reason: Self.text(error)) }
        defer { free(samples) }
        return Self.wav(Self.trimmed(UnsafeBufferPointer(start: samples, count: count)))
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

    /// Without the silence of the added pauses, so that a tap is heard at once: from 0.05 s before the first sound to
    /// 0.15 s after the last. Loudness is measured over 10 ms: soft consonants (the "f" of *finestra*) count as sound,
    /// single clicks don't.
    static func trimmed(_ samples: UnsafeBufferPointer<Float>) -> Slice<UnsafeBufferPointer<Float>> {
        let window = sampleRate / 100
        let loud = stride(from: 0, to: samples.count, by: window).filter { start in
            let part = samples[start..<min(samples.count, start + window)]
            return part.reduce(0) { $0 + $1 * $1 } / Float(part.count) > 0.004 * 0.004
        }
        guard let first = loud.first, let last = loud.last else { return samples[...] }
        return samples[max(0, first - window * 5)..<min(samples.count, last + window * 16)]
    }

    /// 16-bit mono WAV.
    private static func wav(_ samples: Slice<UnsafeBufferPointer<Float>>) -> Data {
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
