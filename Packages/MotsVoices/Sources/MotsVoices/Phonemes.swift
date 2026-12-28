import CEspeak
import Foundation
import MotsCore

/// Text to the phonemes and symbol numbers that Matxa reads. The same steps as Practica's server/matxa.ts.
enum Phonemes {
    static let started: Bool = {
        guard let folder = Bundle.module.resourceURL?.path else { return false }
        return mots_espeak_start(folder)
    }()

    /// Punctuation goes to the model as it is, and the text between is turned into phonemes; "10:30" and "8,50" stay whole.
    private static let marks = try! NSRegularExpression(
        pattern: #"(?:\s*(?:(?<!\d)[:,.]|[:,.](?!\d)|[;!?¡¿—…"«»“”()])+\s*)+"#)

    /// espeak-ng keeps global state: call it from one place at a time (`Matxa` is an actor).
    static func ipa(_ text: String, accent: Accent) -> String? {
        guard started else { return nil }
        let clean = text.precomposedStringWithCanonicalMapping.lowercased()
            .replacing(/[\u{2018}\u{2019}]/, with: "'")
            .replacing(/\s+/, with: " ")
            .trimmingCharacters(in: .whitespaces)
        var out = "", at = clean.startIndex
        func speak(_ part: Substring) -> Bool {
            if part.allSatisfy(\.isWhitespace) { out += part; return true }
            guard let raw = mots_espeak_ipa(String(part), accent.phonemes) else { return false }
            defer { free(raw) }
            out += String(cString: raw)
                .replacing(/\([a-z-]+\)/, with: "")   // "(en)": a word read in another language
                .replacing(/\s+/, with: " ")
                .trimmingCharacters(in: .whitespaces)
            return true
        }
        for match in marks.matches(in: clean, range: NSRange(clean.startIndex..., in: clean)) {
            let range = Range(match.range, in: clean)!
            guard speak(clean[at..<range.lowerBound]) else { return nil }
            out += clean[range]
            at = range.upperBound
        }
        guard speak(clean[at...]) else { return nil }
        return out.trimmingCharacters(in: .whitespaces)
    }

    /// The model's symbol table (text/symbols.py of its demo): a symbol's position is its number. By Unicode scalar,
    /// because some symbols are combining marks.
    private static let symbols: [Unicode.Scalar: Int64] = {
        let punctuation = ";:,.!?¡¿—…\"«»“” "
        let letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
        let ipa = "\u{0251}\u{0250}\u{0252}\u{00E6}\u{0253}\u{0299}\u{03B2}\u{0254}\u{0255}\u{00E7}\u{0257}\u{0256}\u{00F0}\u{02A4}\u{0259}\u{0258}\u{025A}\u{025B}\u{025C}\u{025D}\u{025E}\u{025F}\u{0284}\u{0261}\u{0260}\u{0262}\u{029B}\u{0266}\u{0267}\u{0127}\u{0265}\u{029C}\u{0268}\u{026A}\u{029D}\u{026D}\u{026C}\u{026B}\u{026E}\u{029F}\u{0271}\u{026F}\u{0270}\u{014B}\u{0273}\u{0272}\u{0274}\u{00F8}\u{0275}\u{0278}\u{03B8}\u{0153}\u{0276}\u{0298}\u{0279}\u{027A}\u{027E}\u{027B}\u{0280}\u{0281}\u{027D}\u{0282}\u{0283}\u{0288}\u{02A7}\u{0289}\u{028A}\u{028B}\u{2C71}\u{028C}\u{0263}\u{0264}\u{028D}\u{03C7}\u{028E}\u{028F}\u{0291}\u{0290}\u{0292}\u{0294}\u{02A1}\u{0295}\u{02A2}\u{01C0}\u{01C1}\u{01C2}\u{01C3}\u{02C8}\u{02CC}\u{02D0}\u{02D1}\u{02BC}\u{02B4}\u{02B0}\u{02B1}\u{02B2}\u{02B7}\u{02E0}\u{02E4}\u{02DE}\u{2193}\u{2191}\u{2192}\u{2197}\u{2198}'\u{0329}'\u{1D7B}"
        let all = ("_" + punctuation + letters + ipa).unicodeScalars
        return Dictionary(zip(all, 0...).map { ($0, Int64($1)) }, uniquingKeysWith: { $1 })
    }()

    /// The symbols with a blank (0) before, between and after them; unknown ones are left out.
    static func ids(_ ipa: String) -> [Int64] {
        [0] + ipa.unicodeScalars.compactMap { symbols[$0] }.flatMap { [$0, 0] }
    }
}
