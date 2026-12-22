#if os(tvOS)
import SwiftUI
import XCTest
@testable import Silo

@MainActor
final class TVRowCardTests: XCTestCase {
    func testMovingFocusOnlyInvalidatesTheOldAndNewCards() {
        let inputs = TVRowCardInputs()
        func cards(focus: Int?) -> [TVRowCard<Locale, Text>] {
            (0..<3).map { (index: Int) in
                TVRowCard(inputs: inputs, context: Locale(identifier: "en"), isFocused: index == focus) {
                    Text(verbatim: "Card \(index)")
                }
            }
        }

        let before = cards(focus: 0)
        let after = cards(focus: 1)
        XCTAssertNotEqual(before[0], after[0])
        XCTAssertNotEqual(before[1], after[1])
        XCTAssertEqual(before[2], after[2])
        XCTAssertNotEqual(after[1], cards(focus: nil)[1])
    }

    func testParentAndLocaleChangesInvalidateAFocusedCard() {
        let inputs = TVRowCardInputs()
        let english = Locale(identifier: "en")
        let card = TVRowCard(inputs: inputs, context: english, isFocused: true) { Text("Title") }
        let refreshed = TVRowCard(inputs: TVRowCardInputs(), context: english, isFocused: true) { Text("Title") }
        let localized = TVRowCard(inputs: inputs, context: Locale(identifier: "fr"), isFocused: true) { Text("Titre") }

        XCTAssertNotEqual(card, refreshed)
        XCTAssertNotEqual(card, localized)
    }
}
#endif
