import Foundation
import MotsCore

// Checks the dictionary database from the terminal.
//   mots <db> search <query> [ca|it|es|en]
//   mots <db> show <ca|it|es|en> <word>
let args = CommandLine.arguments
guard args.count >= 4 else {
    print("usage: mots <db> search <query> [lang] | mots <db> show <lang> <word>")
    exit(2)
}
let dictionary = try MotsDictionary(path: args[1])

switch args[2] {
case "search":
    let language = args.count > 4 ? Language(rawValue: args[4]) : nil
    let start = Date()
    let hits = try dictionary.search(args[3], in: language)
    for hit in hits {
        let form = hit.lemma.map { " → \($0)" } ?? ""
        print("\(hit.language.short)  \(hit.word)\(form)  \(hit.note ?? "")")
    }
    print(String(format: "(%d results, %.0f ms)", hits.count, Date().timeIntervalSince(start) * 1000))

case "show":
    guard let language = Language(rawValue: args[3]), args.count > 4 else { exit(2) }
    let start = Date()
    let article = try dictionary.article(for: args[4], in: language)
    let ms = Date().timeIntervalSince(start) * 1000
    if let from = article.arrivedFrom {
        print("(\(from.word): \(from.note ?? "form") of \(article.word))")
    }
    print("# \(article.word) [\(language.name)]")
    for base in article.alsoFormOf { print("(also \(base.note ?? "a form") of \(base.word))") }
    for entry in article.entries {
        print("\n\(entry.partOfSpeech): \(entry.head ?? entry.word)  \(entry.ipa ?? "")")
        for (i, sense) in entry.senses.enumerated() {
            let tags = sense.tags.isEmpty ? "" : " [\(sense.tags.joined(separator: ", "))]"
            print("  \(i + 1). \(sense.gloss)\(tags)")
            for ex in sense.examples { print("     · \(ex.text)\(ex.translation.map { " — \($0)" } ?? "")") }
        }
    }
    print("\n## Translations by meaning")
    for meaning in article.meanings {
        let langs = meaning.translations(from: language).map { lang, terms in
            "\(lang.short): " + terms.prefix(6).map { t in t.note.map { "\(t.word) (\($0))" } ?? t.word }.joined(separator: ", ")
        }
        print("- \(meaning.english) (\(meaning.partOfSpeech)), \(meaning.gloss)\n    " + langs.joined(separator: "  |  "))
    }
    if !article.otherTranslations.isEmpty {
        print("\n## Other translations")
        for lang in article.otherTranslations.keys.sorted() {
            print("  \(lang.short): " + article.otherTranslations[lang]!.map { "\($0.word) (\($0.sources.joined(separator: "+")))" }.joined(separator: ", "))
        }
    }
    print(String(format: "\n(%.0f ms)", ms))

default:
    exit(2)
}
