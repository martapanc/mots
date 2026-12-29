import Foundation

/// How the word of the day is chosen: a fixed round of words, one a day.
public enum DailyWords {
    /// Favourites (given newest first) take the first places of the round, and starter words keep the rest, so a
    /// few favourites don't come back every few days. Words keep their place when a favourite is added:
    /// otherwise the list would move along with the days and could show the same word again.
    public static func round<Word>(favourites: [Word], starters: [Word]) -> [Word] {
        favourites.reversed() + starters.dropFirst(favourites.count)
    }

    /// The same word all day, the next one the day after.
    public static func word<Word>(from round: [Word], on date: Date, calendar: Calendar = .current) -> Word? {
        guard !round.isEmpty else { return nil }
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return round[day % round.count]
    }
}
