import MotsCore
import SwiftUI
import WidgetKit

/// "Word of the day": a word each day from your favourites, topped up with starter words, with its
/// translations. Reads the snapshot the app writes to the App Group; tapping opens the word in Mots.
struct WordEntry: TimelineEntry {
    let date: Date
    let word: WidgetSnapshot.Word?
    let fromFavourites: Bool
}

struct WordProvider: TimelineProvider {
    func placeholder(in context: Context) -> WordEntry {
        WordEntry(date: .now, word: .sample, fromFavourites: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (WordEntry) -> Void) {
        completion(entry(for: .now) ?? placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WordEntry>) -> Void) {
        let today = Calendar.current.startOfDay(for: .now)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today)!
        let entries = [Date.now, tomorrow].compactMap(entry(for:))
        completion(Timeline(entries: entries.isEmpty ? [placeholder(in: context)] : entries, policy: .after(tomorrow)))
    }

    private func entry(for date: Date) -> WordEntry? {
        guard let snapshot = WidgetSnapshot.load() else { return nil }
        return WordEntry(date: date, word: snapshot.word(for: date), fromFavourites: snapshot.fromFavourites)
    }
}

struct WordWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WordEntry

    var body: some View {
        if let word = entry.word {
            content(word)
                .widgetURL(SharedStore.url(for: WordRef(language: word.language, word: word.word)))
        } else {
            Text("Open Mots once to see a word here.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func content(_ word: WidgetSnapshot.Word) -> some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(word.word).font(.headline).widgetAccentable()
                ForEach(word.translations, id: \.language) { t in
                    Text("\(t.language.short) \(t.words.prefix(2).joined(separator: ", "))").font(.caption).lineLimit(1)
                }
            }
        default:
            VStack(alignment: .leading, spacing: family == .systemSmall ? 4 : 6) {
                Text("WORD OF THE DAY")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(word.word)
                    .font(family == .systemSmall ? .title3.weight(.bold) : .title2.weight(.bold))
                    .minimumScaleFactor(0.6)
                    .lineLimit(2)
                Spacer(minLength: 0)
                ForEach(word.translations, id: \.language) { t in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(t.language.short)
                            .font(.caption2.weight(.bold).monospaced())
                            .foregroundStyle(t.language.widgetTint)
                        Text(t.words.prefix(family == .systemSmall ? 2 : 3).joined(separator: ", "))
                            .font(.subheadline)
                            .lineLimit(family == .systemSmall ? 2 : 1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension Language {
    var widgetTint: Color {
        switch self {
        case .catalan: Color(red: 0.86, green: 0.55, blue: 0.0)
        case .italian: Color(red: 0.16, green: 0.58, blue: 0.33)
        case .spanish: Color(red: 0.80, green: 0.20, blue: 0.18)
        case .french: Color(red: 0.42, green: 0.30, blue: 0.75)
        case .english: Color(red: 0.20, green: 0.42, blue: 0.80)
        }
    }
}

extension WidgetSnapshot.Word {
    static let sample = WidgetSnapshot.Word(
        language: .catalan, word: "enyorar",
        translations: [.init(language: .italian, words: ["mancare"]), .init(language: .spanish, words: ["echar de menos", "añorar"])]
    )
}

struct WordWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WordOfTheDay", provider: WordProvider()) { entry in
            WordWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Word of the day")
        .description("A word each day, your favourites included, with its translations.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

@main
struct MotsWidgets: WidgetBundle {
    var body: some Widget { WordWidget() }
}
