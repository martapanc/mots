import MotsCore
import SwiftUI

extension Language {
    /// Each language's colour, for its badge, its translation chips and the widget. Readable as small text (contrast
    /// of 4.5 or more) on its own pale background, in light and dark mode.
    var tint: Color {
        switch self {
        case .catalan: Self.colour(light: (0.55, 0.32, 0.00), dark: (0.98, 0.72, 0.25))
        case .italian: Self.colour(light: (0.08, 0.44, 0.23), dark: (0.40, 0.80, 0.54))
        case .spanish: Self.colour(light: (0.70, 0.14, 0.12), dark: (1.00, 0.52, 0.48))
        case .french: Self.colour(light: (0.42, 0.30, 0.75), dark: (0.74, 0.65, 1.00))
        case .english: Self.colour(light: (0.16, 0.37, 0.74), dark: (0.52, 0.71, 1.00))
        }
    }

    private typealias RGB = (red: CGFloat, green: CGFloat, blue: CGFloat)

    private static func colour(light: RGB, dark: RGB) -> Color {
        Color(UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.red, green: c.green, blue: c.blue, alpha: 1)
        })
    }
}
