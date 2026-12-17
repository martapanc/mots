import MotsCore
import SafariServices
import SwiftUI

extension Language {
    /// Each language's colour, used for its badge and its translation chips.
    var tint: Color {
        switch self {
        case .catalan: Color(red: 0.86, green: 0.55, blue: 0.0)
        case .italian: Color(red: 0.16, green: 0.58, blue: 0.33)
        case .spanish: Color(red: 0.80, green: 0.20, blue: 0.18)
        case .french: Color(red: 0.42, green: 0.30, blue: 0.75)
        case .english: Color(red: 0.20, green: 0.42, blue: 0.80)
        }
    }
}

/// "CA", "IT"… in the language's colour.
struct LanguageBadge: View {
    let language: Language

    var body: some View {
        Text(language.short)
            .font(.caption2.weight(.bold).monospaced())
            .foregroundStyle(language.tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(language.tint.opacity(0.14), in: .capsule)
            .accessibilityLabel(language.name)
    }
}

/// A translation you can tap to open its own page.
struct TermChip: View {
    @Environment(AppModel.self) private var model
    let language: Language
    let word: String
    var note: String? = nil
    var faded = false
    /// Your own translation: marked with a person icon.
    var mine = false
    /// Marked wrong by you (shown only with "Show hidden").
    var struck = false

    var body: some View {
        Button {
            model.open(WordRef(language: language, word: word))
        } label: {
            HStack(spacing: 4) {
                if mine {
                    Image(systemName: "person.fill").font(.caption2).foregroundStyle(language.tint)
                }
                Text(word).font(.body.weight(faded ? .regular : .medium)).strikethrough(struck)
                if let note {
                    Text(note).font(.caption).foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(faded ? .secondary : .primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(language.tint.opacity(faded ? 0.06 : 0.13), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens \(word)")
        .accessibilityValue(mine ? "Your translation" : struck ? "Marked wrong" : "")
    }
}

/// Lays its children out in rows, wrapping like text.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map { $0.width }.max() ?? 0
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for (index, size) in row.items {
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var items: [(Int, CGSize)] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for (index, subview) in subviews.enumerated() {
            var size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
            size.width = min(size.width, width)
            if !rows[rows.count - 1].items.isEmpty, rows[rows.count - 1].width + spacing + size.width > width {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width += (row.items.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.items.append((index, size))
            rows[rows.count - 1] = row
        }
        return rows
    }
}

/// Glosbe for a word, from its language to another. Opened in the app, nothing is copied from it.
enum Glosbe {
    static func url(for word: String, from: Language, to: Language) -> URL? {
        let path = word.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(["/"])) ?? word
        return URL(string: "https://glosbe.com/\(from.code)/\(to.code)/\(path)")
    }

    /// The language to look up in by default: Catalan ↔ Italian, Italian for French, Catalan for the others.
    static func defaultTarget(for language: Language) -> Language {
        switch language {
        case .catalan, .french: .italian
        default: .catalan
        }
    }
}

/// An in-app browser page (SFSafariViewController).
struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}
