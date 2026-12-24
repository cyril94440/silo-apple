#if os(tvOS)
import XCTest
@testable import Silo

@MainActor
final class TVCardBadgesTests: XCTestCase {
    /// Badges are drawn at the current Poster Size and in the current app
    /// language. A layer still waiting when the viewer changes either must not
    /// be saved for the old one. Going back would show the wrong badges.
    func testBadgesQueuedForAnotherPosterSizeOrLanguageAreNotSaved() async throws {
        let size = UICustomizationPreferences.shared.cardPresentation.posterSize
        let otherSize = try XCTUnwrap(CardPosterSize.allCases.first { $0 != size })
        let locale = AppLanguagePreferences.shared.locale
        let otherLocale = Locale(identifier: locale.language.languageCode == .french ? "de" : "fr")
        let current = key(size, locale)
        let badges = TVCardBadges.shared
        badges.prepare([key(otherSize, locale), key(size, otherLocale), current])

        // They are drawn in order, so once the last is ready the others have
        // had their turn.
        let deadline = ContinuousClock.now + .seconds(5)
        while badges.image(for: current) == nil, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertNotNil(badges.image(for: current))
        XCTAssertNil(badges.image(for: key(otherSize, locale)))
        XCTAssertNil(badges.image(for: key(size, otherLocale)))
    }

    /// A card showing live badges changes to their image once it is drawn. One
    /// with nothing to draw doesn't wait for an image that never comes.
    func testACardIsHandedItsImageOnceDrawn() async throws {
        let size = UICustomizationPreferences.shared.cardPresentation.posterSize
        let locale = AppLanguagePreferences.shared.locale
        let badges = TVCardBadges.shared
        let waiting = key(size, locale, width: 361)
        XCTAssertNil(badges.image(for: waiting))

        async let first = badges.drawnImage(for: waiting)
        async let second = badges.drawnImage(for: waiting)
        let images = await [first, second]
        let drawn = try XCTUnwrap(badges.image(for: waiting))
        XCTAssertTrue(images.allSatisfy { $0 === drawn })

        let empty = await badges.drawnImage(for: key(size, locale, played: false))
        XCTAssertNil(empty)
    }

    private func key(_ posterSize: CardPosterSize, _ locale: Locale, played: Bool = true, width: CGFloat = 360) -> TVCardBadges.Key {
        TVCardBadges.Key(
            data: nil, played: played, episodesLeft: nil,
            prefs: CardOverlayPrefs(version: 2, preset: .vibrant, order: [], items: [:]),
            variant: .wide, hasProgressBar: false, width: width, height: 202,
            posterSize: posterSize, scale: 1, locale: locale
        )
    }
}
#endif
