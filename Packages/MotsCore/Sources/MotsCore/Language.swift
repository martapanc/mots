/// The four languages of the dictionary, in the order the app shows them.
public enum Language: String, CaseIterable, Sendable, Codable, Identifiable, Comparable {
    case catalan = "ca"
    case italian = "it"
    case spanish = "es"
    case english = "en"

    public var id: String { rawValue }
    public var code: String { rawValue }

    /// The language's own name ("català", "italiano"…).
    public var name: String {
        switch self {
        case .catalan: "català"
        case .italian: "italiano"
        case .spanish: "español"
        case .english: "English"
        }
    }

    /// Short label for chips and badges.
    public var short: String { rawValue.uppercased() }

    public static func < (a: Language, b: Language) -> Bool {
        allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)!
    }
}
