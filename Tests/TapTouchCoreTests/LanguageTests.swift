import Testing
@testable import TapTouchCore

@Suite struct LanguageTests {
    @Test(arguments: [["de"], ["de-AT", "en"], ["de_CH"], ["DE"]])
    func germanWhenTheFirstChoiceIsGerman(list: [String]) {
        #expect(Language(preferredLocalizations: list) == .german)
    }

    @Test(arguments: [["en"], ["en_GB"], ["ja"], ["en", "de"], [], ["den"], ["da"]])
    func englishOtherwise(list: [String]) {
        #expect(Language(preferredLocalizations: list) == .english)
    }
}
