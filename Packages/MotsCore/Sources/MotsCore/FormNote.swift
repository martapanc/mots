/// Spells out the abbreviated grammar notes the database stores for inflected forms
/// ("1sg pres ind" → "1st person singular present indicative"). See ABBREV in tools/build_db.py.
public func expandFormNote(_ note: String) -> String {
    let person = ["1": "1st person", "2": "2nd person", "3": "3rd person", "1/3": "1st/3rd person"]
    let words = [
        "sg": "singular", "pl": "plural", "pres": "present", "ind": "indicative", "subj": "subjunctive",
        "impf": "imperfect", "pret": "preterite", "imp": "imperative", "cond": "conditional", "fut": "future",
        "pasthist": "past historic", "pp": "past participle", "ptcp": "participle", "ger": "gerund",
        "inf": "infinitive", "m": "masculine", "f": "feminine", "msg": "masculine singular",
        "fsg": "feminine singular", "mpl": "masculine plural", "fpl": "feminine plural",
    ]
    var out: [String] = []
    for token in note.split(separator: " ").map(String.init) {
        // "1sg", "3pl", "1/3sg": a person glued to a number.
        if let split = token.firstIndex(where: { $0.isLetter }), split != token.startIndex,
           let p = person[String(token[..<split])], let n = words[String(token[split...])] {
            out.append("\(p) \(n)")
        } else {
            out.append(words[token] ?? person[token] ?? token)
        }
    }
    return out.joined(separator: " ")
}
