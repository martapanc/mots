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

/// The accents with their own button on a word's page: always at least one. Saved as "central,valencian".
public struct AccentChoice: RawRepresentable, Equatable, Sendable {
    public private(set) var accents: [Accent]

    public static let standard = AccentChoice(accents: [.central, .northwestern])

    private init(accents: [Accent]) { self.accents = accents }

    public init?(rawValue: String) {
        let saved = rawValue.split(separator: ",").map(String.init)
        let accents = Accent.allCases.filter { saved.contains($0.rawValue) }
        guard !accents.isEmpty else { return nil }
        self.accents = accents
    }

    public var rawValue: String { accents.map(\.rawValue).joined(separator: ",") }

    public func contains(_ accent: Accent) -> Bool { accents.contains(accent) }

    /// Adds or removes an accent, in the usual order. The last one stays.
    public mutating func set(_ accent: Accent, _ on: Bool) {
        let new = Accent.allCases.filter { $0 == accent ? on : contains($0) }
        if !new.isEmpty { accents = new }
    }
}
