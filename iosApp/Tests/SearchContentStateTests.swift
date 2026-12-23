import Observation
import XCTest
@testable import Silo

@MainActor
final class SearchContentStateTests: XCTestCase {
    private final class Flag: @unchecked Sendable {
        var fired = false
    }

    /// The results stay up while a new search or the next page loads. The
    /// loading flags must not re-render them.
    func testLoadingFlagsDoNotInvalidateShownResults() {
        let model = SearchViewModel()
        model.results = [movie("a")]

        let invalidated = Flag()
        withObservationTracking { _ = model.contentState } onChange: { invalidated.fired = true }
        model.isSearching = true
        model.isSearchingPeople = true
        model.isSearchingBoxSets = true

        XCTAssertFalse(invalidated.fired)
        XCTAssertEqual(model.contentState, .results)

        model.results = []
        XCTAssertTrue(invalidated.fired)
        XCTAssertEqual(model.contentState, .loading)
    }

    func testAnEmptyPageFollowsEveryLookup() {
        let model = SearchViewModel()
        XCTAssertEqual(model.contentState, .prompt)

        let invalidated = Flag()
        withObservationTracking { _ = model.contentState } onChange: { invalidated.fired = true }
        model.isSearchingBoxSets = true
        XCTAssertTrue(invalidated.fired)
        XCTAssertEqual(model.contentState, .loading)

        model.isSearchingBoxSets = false
        model.hasSearched = true
        XCTAssertEqual(model.contentState, .noResults)
    }

    private func movie(_ id: String) -> BrowseItem {
        BrowseItem(
            contentId: id, type: "movie", title: id, year: nil, genres: nil, contentRating: nil,
            advisoryAge: nil, advisorySource: nil, status: nil, ratingImdb: nil, ratingTmdb: nil,
            ratingRtCritic: nil, ratingRtAudience: nil, runtime: nil, originalLanguage: nil,
            studios: nil, networks: nil, showStatus: nil, overview: nil, posterThumbhash: nil,
            backdropThumbhash: nil, addedAt: nil, releaseDate: nil, lastAirDate: nil,
            userState: nil, overlaySummary: nil
        )
    }
}
