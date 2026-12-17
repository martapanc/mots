import Foundation
import Testing
@testable import MotsCore

/// A tiny dictionary with the same schema as the real one.
private func fixture() throws -> MotsDictionary {
    let path = FileManager.default.temporaryDirectory.appendingPathComponent("mots-\(UUID().uuidString).sqlite").path
    let db = try MotsDictionary.create(at: path)
    try db.execute(#"""
        INSERT INTO entry VALUES
          (1, 'ca', 'enyorar', 'verb', 'enyorar (first-person singular present enyoro)', NULL,
           '[{"g":"to long for, yearn for","x":[["Enyoro la meva terra.","I miss my homeland."]]}]'),
          (2, 'ca', 'anar', 'verb', NULL, NULL, '[{"g":"to go"}]'),
          (3, 'ca', 'fer', 'verb', NULL, NULL, '[{"g":"to do, to make"}]'),
          (4, 'ca', 'col·legi', 'noun', 'col·legi m', NULL, '[{"g":"school","t":["colloquial"]}]'),
          (5, 'ca', 'fet', 'noun', 'fet m', NULL, '[{"g":"fact"}]'), (6, 'ca', 'casa', 'noun', NULL, NULL, '[{"g":"house"}]');
        INSERT INTO meaning VALUES (10, 'miss', 'verb', 'to feel the absence of'), (11, 'long', 'verb', 'to wait, to aspire'),
          (12, 'go', 'verb', 'to move'), (13, 'head', 'verb', 'to move in a specified direction');
        INSERT INTO meaning_word VALUES
          (11, 'en', 'long', NULL), (11, 'ca', 'enyorar', NULL), (11, 'it', 'bramare', NULL),
          (10, 'en', 'miss', NULL), (10, 'ca', 'enyorar', NULL), (10, 'ca', 'trobar a faltar', NULL),
          (10, 'it', 'mancare', NULL), (10, 'es', 'extrañar', 'Latin-America'), (10, 'es', 'echar de menos', NULL),
          (13, 'en', 'head', NULL), (13, 'ca', 'anar', NULL), (13, 'it', 'andare', NULL), (13, 'es', 'dirigirse', NULL),
          (12, 'en', 'go', NULL), (12, 'ca', 'anar', NULL), (12, 'it', 'andare', NULL), (12, 'es', 'ir', NULL);
        INSERT INTO pair VALUES ('ca', 'enyorar', 'it', 'rammaricare', 'apertium'),
          ('ca', 'enyorar', 'it', 'mancare', 'apertium'), ('ca', 'enyorar', 'it', 'nostalgia', 'apertium'),
          ('ca', 'enyorar', 'it', 'nostalgia', 'itwikt'), ('ca', 'cases', 'it', 'cases', 'apertium');
        INSERT INTO headword VALUES
          ('enyorar', 'ca', 'enyorar', '', 'to long for', 20), ('anar', 'ca', 'anar', '', 'to go', 50),
          ('fer', 'ca', 'fer', '', 'to do', 60), ('collegi', 'ca', 'col·legi', '', 'school', 5),
          ('vaig', 'ca', 'vaig', 'anar', '1sg pres ind', 0), ('enyoro', 'ca', 'enyoro', 'enyorar', '1sg pres ind', 0),
          ('mancare', 'it', 'mancare', '', 'to miss', 30), ('enyor', 'ca', 'enyor', '', NULL, 1),
          ('fet', 'ca', 'fet', '', 'fact', 10), ('fet', 'ca', 'fet', 'fer', 'pp', 0),
          ('cases', 'ca', 'cases', '', NULL, 1), ('casa', 'it', 'casa', '', 'house', 90), ('casa', 'ca', 'Casà', '', NULL, 1), ('cases', 'ca', 'cases', 'casa', 'pl', 0), ('casa', 'ca', 'casa', '', 'house', 40);
        INSERT INTO meta VALUES ('built', '2026-12-17');
        INSERT INTO conjugation VALUES ('ca', 'anar', '{"inf":"anar","ger":"anant","pp":["anat","anada","anats","anades"],"ind.pres":[["vaig"],["vas"],["va"],["anem"],["aneu"],["van"]],"ind.pret":[["aní"],["anares"],["anà"],["anàrem"],["anàreu"],["anaren"]],"imp":[[],["ves"],["vagi"],["anem"],["aneu"],["vagin"]]}');
        """#)
    return try MotsDictionary(path: path)
}

@Test func foldingIgnoresCaseAccentsAndMiddleDot() {
    #expect(fold("Col·legi") == "collegi")
    #expect(fold("CAFÈ") == "cafe")
    #expect(fold("anar-se’n") == "anar-se'n")
    #expect(fold("niño") == "nino")
    #expect(fold("perché ") == "perche")
}

@Test func searchFindsPrefixesWithoutAccents() throws {
    let dictionary = try fixture()
    #expect(try dictionary.search("collegi").map(\.word) == ["col·legi"])
    // Exact match first, then headwords by rank, then forms.
    #expect(try dictionary.search("enyor").map(\.word) == ["enyor", "enyorar", "enyoro"])
    #expect(try dictionary.search("enyor", in: .italian).isEmpty)
    #expect(try dictionary.search("  ").isEmpty)
}

@Test func exactMatchesFollowThePreferredLanguages() throws {
    let dictionary = try fixture()
    #expect(try dictionary.search("casa").map(\.word) == ["casa", "casa", "Casà"])
    #expect(try dictionary.search("casa").map(\.language) == [.catalan, .italian, .catalan])
    #expect(try dictionary.search("casa", preferred: [.italian, .catalan]).map(\.language) == [.italian, .catalan, .catalan])
}

@Test func shortPrefixesLeaveOutForms() throws {
    let dictionary = try fixture()
    #expect(try dictionary.search("va").isEmpty)
    #expect(try dictionary.search("vaig").map(\.word) == ["vaig"])
}

@Test func formHitsPointToTheirLemma() throws {
    let hit = try #require(try fixture().search("vaig").first)
    #expect(hit.target == "anar")
    #expect(hit.note == "1st person singular present indicative")
}

@Test func articleGroupsTranslationsByMeaning() throws {
    let article = try fixture().article(for: "enyorar", in: .catalan)
    #expect(article.arrivedFrom == nil)
    #expect(article.entries.first?.senses.first?.examples.first?.translation == "I miss my homeland.")
    // "miss" has words in three other languages, "long" in two: it comes first.
    #expect(article.meanings.map(\.english) == ["miss", "long"])
    let miss = article.meanings[0]
    #expect(miss.words[.italian]?.map(\.word) == ["mancare"])
    // Plain words before labelled ones.
    #expect(miss.words[.spanish]?.map(\.word) == ["echar de menos", "extrañar"])
    #expect(miss.translations(from: .catalan).map(\.0) == [.italian, .spanish, .english])
    #expect(Language.allCases.map(\.code) == ["ca", "it", "es", "fr", "en"])
}

@Test func meaningsNamedInTheDefinitionComeFirst() throws {
    // Both have words in three languages; anar is defined as "to go".
    #expect(try fixture().article(for: "anar", in: .catalan).meanings.map(\.english) == ["go", "head"])
}

@Test func otherTranslationsSkipWordsAlreadyShownAndRankAgreement() throws {
    let other = try fixture().article(for: "enyorar", in: .catalan).otherTranslations
    #expect(other[.italian]?.map(\.word) == ["nostalgia", "rammaricare"])
    #expect(other[.italian]?.first?.sources == ["apertium", "itwikt"])
}

@Test func articleWorksFromTheOtherSide() throws {
    let article = try fixture().article(for: "mancare", in: .italian)
    #expect(article.meanings.first?.words[.catalan]?.map(\.word) == ["enyorar", "trobar a faltar"])
    #expect(article.otherTranslations[.catalan]?.map(\.word) == nil)  // shown in the meaning already
}

@Test func inflectedFormsLeadToTheirLemma() throws {
    let article = try fixture().article(for: "vaig", in: .catalan)
    #expect(article.word == "anar")
    #expect(article.arrivedFrom == Redirect(word: "vaig", note: "1st person singular present indicative"))
    #expect(article.meanings.first?.words[.italian]?.first?.word == "andare")
}

@Test func pronominalVerbsLeadToTheBaseVerb() throws {
    let article = try fixture().article(for: "fer-se", in: .catalan)
    #expect(article.word == "fer")
    #expect(article.arrivedFrom?.note == "pronominal")
    #expect(MotsDictionary.withoutPronoun("anar-se'n", in: .catalan) == "anar")
    #expect(MotsDictionary.withoutPronoun("alzarsi", in: .italian) == "alzare")
    #expect(MotsDictionary.withoutPronoun("irse", in: .spanish) == "ir")
    #expect(MotsDictionary.withoutPronoun("se souvenir", in: .french) == "souvenir")
    #expect(MotsDictionary.withoutPronoun("s'asseoir", in: .french) == "asseoir")
    #expect(MotsDictionary.withoutPronoun("casa", in: .catalan) == nil)
}

@Test func aFormWithOnlyWordListPairsLeadsToItsLemma() throws {
    let article = try fixture().article(for: "cases", in: .catalan)
    #expect(article.word == "casa")
    #expect(article.arrivedFrom == Redirect(word: "cases", note: "plural"))
}

@Test func aWordThatIsAlsoAFormLinksToItsLemma() throws {
    let article = try fixture().article(for: "fet", in: .catalan)
    #expect(article.word == "fet")
    #expect(article.alsoFormOf == [Redirect(word: "fer", note: "past participle")])
}

@Test func verbsHaveTheirConjugation() throws {
    let conjugation = try #require(try fixture().article(for: "vaig", in: .catalan).conjugation)
    #expect(conjugation.infinitive == "anar")
    #expect(conjugation.participles == ["anat", "anada", "anats", "anades"])
    // Stored tenses in display order, with the periphrastic past after the simple past.
    #expect(conjugation.tenses.map(\.id) == ["ind.pres", "ind.pret", "ind.perif", "imp"])
    #expect(conjugation.tenses[2].forms[0] == ["vaig anar"])
    #expect(conjugation.tenses[3].forms[0].isEmpty)  // no 1st person singular imperative
    #expect(try fixture().article(for: "enyorar", in: .catalan).conjugation == nil)
}

@Test func unknownWordsGiveAnEmptyArticle() throws {
    #expect(try fixture().article(for: "xyzzy", in: .catalan).isEmpty)
}

@Test func formNotesAreSpelledOut() {
    #expect(expandFormNote("3pl fut ind") == "3rd person plural future indicative")
    #expect(expandFormNote("fpl") == "feminine plural")
    #expect(expandFormNote("pp") == "past participle")
    #expect(expandFormNote("1/3sg impf subj") == "1st/3rd person singular imperfect subjunctive")
}

@Test func metadataIsReadable() throws {
    #expect(try fixture().info()["built"] == "2026-12-17")
}
