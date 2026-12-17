import Foundation

/// The search key for a word: lower case, accents and the Catalan middle dot removed, curly apostrophe
/// straightened. Must match `fold()` in tools/build_db.py, which builds the `headword.fold` column.
public func fold(_ text: String) -> String {
    let straightened = text.replacingOccurrences(of: "·", with: "").replacingOccurrences(of: "’", with: "'")
    // Python: unicodedata.normalize("NFKD", s.lower()) then drop characters with a combining class.
    let decomposed = straightened.lowercased().decomposedStringWithCompatibilityMapping
    var out = String.UnicodeScalarView()
    for scalar in decomposed.unicodeScalars where scalar.properties.canonicalCombiningClass == .notReordered {
        out.append(scalar)
    }
    return String(out).trimmingCharacters(in: .whitespacesAndNewlines)
}
