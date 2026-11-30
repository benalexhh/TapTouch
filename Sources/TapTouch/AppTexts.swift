import Foundation
import TapTouchCore

/// Die Texte in der Sprache, die macOS für TapTouch gewählt hat. Einmal beim Start gelesen.
let texts = Texts(language: Language(preferredLocalizations: Bundle.main.preferredLocalizations))
