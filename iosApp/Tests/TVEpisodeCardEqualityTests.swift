#if os(tvOS)
import SwiftUI
import XCTest
@testable import Silo

@MainActor
final class TVEpisodeCardEqualityTests: XCTestCase {
    func testASkippedCardCallsTheLatestActions() async throws {
        let actions = TVEpisodeCardActions()
        var calls: [String] = []
        actions.onSelect = { calls.append("old select \($0)") }
        actions.onSetFavorite = { id, _ in calls.append("old favorite \(id)"); return .applied }
        let mounted = try card(actions: actions)

        actions.onSelect = { calls.append("new select \($0)") }
        actions.onSetFavorite = { id, isOn in calls.append("new favorite \(id) \(isOn)"); return .applied }
        XCTAssertEqual(mounted, try card(actions: actions), "New actions alone must not redraw the card")

        mounted.onSelect("episode-1")
        _ = await mounted.onSetFavorite?("episode-1", true)
        XCTAssertEqual(calls, ["new select episode-1", "new favorite episode-1 true"])
    }

    func testEveryDrawnValueRedrawsTheCard() throws {
        let base = try card()
        XCTAssertEqual(base, try card())
        XCTAssertNotEqual(base, try card(isCurrent: true))
        XCTAssertNotEqual(base, try card(played: true))
        XCTAssertNotEqual(base, try card(isFavorite: true))
        XCTAssertNotEqual(base, try card(inWatchlist: true))
        XCTAssertNotEqual(base, try card(hasFavoriteAction: false), "The menu gained or lost an action")
    }

    private func card(
        actions: TVEpisodeCardActions? = nil,
        played: Bool = false,
        isCurrent: Bool = false,
        isFavorite: Bool = false,
        inWatchlist: Bool = false,
        hasFavoriteAction: Bool = true
    ) throws -> TVEpisodeCard {
        let json = #"{"content_id":"episode-1","season_number":1,"episode_number":1,"title":"Pilot","runtime":42,"user_data":{"played":\#(played)}}"#
        let actions = actions ?? TVEpisodeCardActions()
        if actions.onSetFavorite == nil, hasFavoriteAction { actions.onSetFavorite = { _, _ in .applied } }
        return TVEpisodeCard(
            episode: try HTTPClient.makeJSONDecoder().decode(EpisodeListItem.self, from: Data(json.utf8)),
            spoilers: .off,
            isCurrent: isCurrent,
            onSelect: actions.select,
            initialIsFavorite: isFavorite,
            onSetFavorite: actions.setFavorite,
            initialInWatchlist: inWatchlist
        )
    }
}
#endif
