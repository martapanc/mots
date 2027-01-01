import Foundation
import Testing
@testable import MotsCore

@Test func notesKeepTranslationsInOrderWithoutRepeats() {
    var notes = UserNotes()
    notes.addTranslation("avere voglia", in: .italian, for: "tenir ganes", in: .catalan)
    notes.addTranslation("aver voglia", in: .italian, for: "tenir ganes", in: .catalan)
    notes.addTranslation("avere voglia ", in: .italian, for: "tenir ganes", in: .catalan)
    #expect(notes.entry(for: "tenir ganes", in: .catalan)?.translations(in: .italian) == ["avere voglia", "aver voglia"])
    notes.removeTranslation("aver voglia", in: .italian, for: "tenir ganes", in: .catalan)
    #expect(notes.entry(for: "tenir ganes", in: .catalan)?.translations(in: .italian) == ["avere voglia"])
}

@Test func anEntryWithNothingLeftIsRemoved() {
    var notes = UserNotes()
    notes.setNote("from the song", for: "enyorar", in: .catalan)
    notes.setHidden(true, "rammaricare", in: .italian, for: "enyorar", in: .catalan)
    #expect(notes.entry(for: "enyorar", in: .catalan)?.isHidden("rammaricare", in: .italian) == true)
    notes.setHidden(false, "rammaricare", in: .italian, for: "enyorar", in: .catalan)
    notes.setNote("  ", for: "enyorar", in: .catalan)
    #expect(notes.entry(for: "enyorar", in: .catalan) == nil)
    #expect(notes.entries.isEmpty)
}

@Test func yourWordsAreSearchable() {
    var notes = UserNotes()
    notes.addTranslation("avere voglia", in: .italian, for: "tenir ganes", in: .catalan)
    notes.setNote("una nota", for: "fer cas", in: .catalan)
    #expect(notes.search("TENIR").map(\.word) == ["tenir ganes"])
    #expect(notes.search("tenir").first?.note == "avere voglia")
    #expect(notes.search("fer").first?.note == "una nota")
    #expect(notes.search("tenir", in: .italian).isEmpty)
}

@Test func notesSurviveASaveAndLoad() throws {
    var notes = UserNotes()
    notes.addTranslation("echar de menos", in: .spanish, for: "enyorar", in: .catalan)
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("notes-\(UUID().uuidString).json")
    try notes.save(to: url)
    #expect(try UserNotes.load(from: url) == notes)
    #expect(try UserNotes.load(from: url.appendingPathExtension("missing")).entries.isEmpty)
}

@Test func damagedNotesAreSetAsideNotLost() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("notes-\(UUID().uuidString).json")
    try Data("{ half a fi".utf8).write(to: url)
    let damaged = try #require(throws: UserNotes.Damaged.self) { try UserNotes.load(from: url) }
    #expect(try String(contentsOf: damaged.copy, encoding: .utf8) == "{ half a fi")
    #expect(try UserNotes.load(from: url).entries.isEmpty)
}

@Test func unreadableNotesAreAnErrorNotAnEmptyList() throws {
    // A folder in the file's place: it's there, but reading it fails.
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("notes-\(UUID().uuidString).json")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    #expect(throws: CocoaError.self) { try UserNotes.load(from: url) }
    #expect(FileManager.default.fileExists(atPath: url.path))
}

@Test func notesWithMissingFieldsLoad() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("notes-\(UUID().uuidString).json")
    try Data(#"{"entries":{"ca:enyorar":{"note":"from the song"}}}"#.utf8).write(to: url)
    #expect(try UserNotes.load(from: url).entry(for: "enyorar", in: .catalan)?.note == "from the song")
}

@Test func topTranslationsPutYoursFirstAndSkipHidden() throws {
    let path = FileManager.default.temporaryDirectory.appendingPathComponent("mots-\(UUID().uuidString).sqlite").path
    let db = try MotsDictionary.create(at: path)
    try db.execute(#"""
        INSERT INTO meaning VALUES (1, 'miss', 'verb', 'to feel the absence of'), (2, 'long', 'verb', 'to wait');
        INSERT INTO meaning_word VALUES (1, 'ca', 'enyorar', NULL), (1, 'it', 'mancare', NULL), (1, 'it', 'rimpiangere', NULL),
          (2, 'ca', 'enyorar', NULL), (2, 'it', 'bramare', NULL), (1, 'es', 'añorar', NULL);
        INSERT INTO pair VALUES ('ca', 'enyorar', 'it', 'rammaricare', 'apertium');
        """#)
    let article = try MotsDictionary(path: path).article(for: "enyorar", in: .catalan)
    #expect(article.topTranslations(to: .italian, limit: 10) == ["mancare", "bramare", "rimpiangere", "rammaricare"])
    var notes = UserNotes()
    notes.addTranslation("avere nostalgia di", in: .italian, for: "enyorar", in: .catalan)
    notes.setHidden(true, "bramare", in: .italian, for: "enyorar", in: .catalan)
    let entry = notes.entry(for: "enyorar", in: .catalan)
    #expect(article.topTranslations(to: .italian, notes: entry) == ["avere nostalgia di", "mancare", "rimpiangere"])
}

@Test func practicaTextIsOneTabSeparatedLinePerWord() {
    let text = PracticaExport.text(
        [("enyorar", ["mancare", "bramare"]), ("xyz", []), ("tenir\tganes", ["avere voglia"])], from: .catalan, to: .italian
    )
    #expect(text == "català\titaliano\nenyorar\tmancare / bramare\ntenir ganes\tavere voglia\n")
}
