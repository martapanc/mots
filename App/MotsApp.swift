import MotsCore
import SwiftUI

@main
struct MotsApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            SearchView()
                .environment(model)
                #if DEBUG
                .onAppear(perform: applyLaunchArguments)
                #endif
        }
    }

    #if DEBUG
    /// For checking screens on the simulator without tapping: `-open ca:enyorar`, `-query enyor`.
    private func applyLaunchArguments() {
        let defaults = UserDefaults.standard
        if let open = defaults.string(forKey: "open"), let colon = open.firstIndex(of: ":"),
           let language = Language(rawValue: String(open[..<colon])) {
            model.open(WordRef(language: language, word: String(open[open.index(after: colon)...])))
        }
    }
    #endif
}
