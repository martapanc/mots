import MotsCore

extension Accent {
    /// The espeak-ng voice that writes the accent's phonemes.
    var phonemes: String {
        switch self {
        case .central: "ca"
        case .northwestern: "ca-nw"
        case .valencian: "ca-va"
        case .balearic: "ca-ba"
        }
    }

    /// The speaker's number in the model.
    func speaker(_ gender: VoiceGender) -> Int64 {
        switch self {
        case .balearic: gender == .man ? 0 : 1       // Quim, Olga
        case .central: gender == .man ? 2 : 3        // Grau, Elia
        case .northwestern: gender == .man ? 4 : 5   // Pere, Emma
        case .valencian: gender == .man ? 6 : 7      // Lluc, Gina
        }
    }
}
