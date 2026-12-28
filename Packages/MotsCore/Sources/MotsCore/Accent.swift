/// The Catalan accents the app can read aloud (the voices are in MotsVoices).
public enum Accent: String, CaseIterable, Sendable, Identifiable {
    case central, northwestern, valencian, balearic

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .central: "Central"
        case .northwestern: "North-western"
        case .valencian: "Valencian"
        case .balearic: "Balearic"
        }
    }
}

/// Each accent has a woman's and a man's voice.
public enum VoiceGender: String, CaseIterable, Sendable, Identifiable {
    case woman, man
    public var id: String { rawValue }
    public var name: String { self == .woman ? "Woman" : "Man" }
}
