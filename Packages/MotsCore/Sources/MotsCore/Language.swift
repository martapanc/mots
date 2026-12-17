/// The languages of the dictionary, in the order the app shows them.
public enum Language: String, CaseIterable, Sendable, Codable, Identifiable, Comparable {
    case catalan = "ca"
    case italian = "it"
    case spanish = "es"
    case french = "fr"
    case english = "en"

    public var id: String { rawValue }
    public var code: String { rawValue }

    /// The language's own name ("català", "italiano"…).
    public var name: String {
        switch self {
        case .catalan: "català"
        case .italian: "italiano"
        case .spanish: "español"
        case .french: "français"
        case .english: "English"
        }
    }

    /// The system voice used to read words aloud (Catalan: ca-ES, Spanish: es-ES…).
    public var voice: String {
        switch self {
        case .catalan: "ca-ES"
        case .italian: "it-IT"
        case .spanish: "es-ES"
        case .french: "fr-FR"
        case .english: "en-GB"
        }
    }

    /// Short label for chips and badges.
    public var short: String { rawValue.uppercased() }

    public static func < (a: Language, b: Language) -> Bool {
        allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)!
    }
}
