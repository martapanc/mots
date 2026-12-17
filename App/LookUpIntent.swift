import AppIntents
import Foundation
import MotsCore

/// "Look up a word": from Spotlight, Siri or Shortcuts. Opens Mots on the word's page.
/// It runs in the app (openAppWhenRun), which picks the word up from the shared defaults.
struct LookUpWordIntent: AppIntent {
    static let title: LocalizedStringResource = "Look up a word"
    static let description = IntentDescription("Opens a word in Mots, in Catalan, Italian, Spanish, French or English.")
    static let openAppWhenRun = true

    @Parameter(title: "Word", requestValueDialog: "Which word?")
    var word: String

    @Parameter(title: "Language", description: "Leave empty to find the word in any language.")
    var language: LanguageEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Look up \(\.$word) in \(\.$language)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        SharedStore.defaults.set("\(language?.language.code ?? ""):\(word)", forKey: SharedStore.pendingLookupKey)
        NotificationCenter.default.post(name: .motsLookUp, object: nil)
        return .result()
    }
}

enum LanguageEntity: String, AppEnum {
    case catalan = "ca", italian = "it", spanish = "es", french = "fr", english = "en"

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Language"
    static let caseDisplayRepresentations: [LanguageEntity: DisplayRepresentation] = [
        .catalan: "Catalan", .italian: "Italian", .spanish: "Spanish", .french: "French", .english: "English",
    ]

    var language: Language { Language(rawValue: rawValue)! }
}

struct MotsShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LookUpWordIntent(),
            phrases: ["Look up a word in \(.applicationName)", "\(.applicationName) look up"],
            shortTitle: "Look up a word",
            systemImageName: "character.book.closed"
        )
    }
}

extension Notification.Name {
    static let motsLookUp = Notification.Name("mots.lookUp")
}
