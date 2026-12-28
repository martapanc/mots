import MotsCore
import Testing

@Test func accentChoiceKeepsOrderAndAtLeastOne() {
    var choice = AccentChoice.standard
    #expect(choice.accents == [.central, .northwestern])
    choice.set(.balearic, true)
    choice.set(.central, false)
    #expect(choice.accents == [.northwestern, .balearic])
    choice.set(.valencian, true)
    #expect(choice.accents == [.northwestern, .valencian, .balearic])
    for accent in Accent.allCases { choice.set(accent, false) }
    #expect(choice.accents == [.balearic])
}

@Test func accentChoiceSavesAndLoads() {
    #expect(AccentChoice(rawValue: "valencian,central")?.accents == [.central, .valencian])
    #expect(AccentChoice(rawValue: AccentChoice.standard.rawValue) == .standard)
    #expect(AccentChoice(rawValue: "central,unknown")?.accents == [.central])
    #expect(AccentChoice(rawValue: "") == nil)
}
