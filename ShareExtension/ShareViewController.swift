import MotsCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// "Look up in Mots" in the share sheet: select a word anywhere, share it, and its page opens in a sheet.
/// Reads the dictionary from the app bundle and shares history and notes through the App Group.
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        Task { @MainActor [weak self] in
            guard let self else { return }
            let text = await sharedText()
            let context = extensionContext
            let host = UIHostingController(rootView: LookUpView(text: text) {
                context?.completeRequest(returningItems: nil)
            })
            addChild(host)
            host.view.frame = view.bounds
            host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(host.view)
            host.didMove(toParent: self)
        }
    }

    private func sharedText() async -> String {
        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            if let text = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
                return text
            }
        }
        return ""
    }
}

/// The shared text's matches; when one matches exactly, its page opens straight away.
struct LookUpView: View {
    let text: String
    var close: () -> Void
    @State private var model = AppModel()
    @State private var hits: [SearchHit] = []
    @State private var searched = false

    /// The first line, trimmed of spaces and punctuation around it ("enyorar," → "enyorar").
    private var query: String {
        let line = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        return line.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters).subtracting(["'", "-", "·"]))
    }

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.path) {
            List {
                if searched && hits.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
                ForEach(hits) { hit in
                    Button { model.open(WordRef(language: hit.language, word: hit.target)) } label: {
                        HitRow(hit: hit)
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle(query.isEmpty ? "Mots" : query)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: WordRef.self) { ArticleView(ref: $0) }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: close)
                }
            }
        }
        .notesAlert(model)
        .environment(model)
        .task {
            hits = await model.search(query, in: nil)
            searched = true
            // One exact match: open it. Several (casa in CA, IT, ES): let the list choose.
            let exact = hits.filter { fold($0.word) == fold(query) }
            if exact.count == 1, let hit = exact.first {
                model.open(WordRef(language: hit.language, word: hit.target))
            }
        }
    }
}
