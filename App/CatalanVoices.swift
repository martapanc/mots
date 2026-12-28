import Foundation
import MotsCore
import MotsVoices

extension Matxa: CatalanVoices {
    /// The voices in the app bundle, if tools/voices.sh put the model there before the build.
    static let bundled = Bundle.main.url(forResource: "matxa", withExtension: "onnx").map { Matxa(model: $0) }
}
