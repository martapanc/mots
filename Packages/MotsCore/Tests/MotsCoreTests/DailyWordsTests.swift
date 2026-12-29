import Foundation
import MotsCore
import Testing

private let starters = (0..<30).map { "s\($0)" }
private let today = Date(timeIntervalSince1970: 1_798_540_000)

private func day(_ n: Int) -> Date { Calendar.current.date(byAdding: .day, value: n, to: today)! }

@Test func oneFavouriteStillGivesADifferentWordEachDay() {
    let round = DailyWords.round(favourites: ["f"], starters: starters)
    let words = (0..<30).compactMap { DailyWords.word(from: round, on: day($0)) }
    #expect(Set(words).count == 30)
    #expect(words.contains("f"))
}

@Test func addingAFavouriteEveryDayNeverRepeatsYesterdaysWord() {
    var favourites: [String] = []
    var last: String?
    for n in 0..<30 {
        let word = DailyWords.word(from: DailyWords.round(favourites: favourites, starters: starters), on: day(n))
        #expect(word != last)
        last = word
        favourites.insert("f\(n)", at: 0)
    }
}

@Test func manyFavouritesLeaveNoStarters() {
    let favourites = (0..<40).map { "f\($0)" }
    #expect(Set(DailyWords.round(favourites: favourites, starters: starters)) == Set(favourites))
    #expect(DailyWords.word(from: [String](), on: today) == nil)
}
