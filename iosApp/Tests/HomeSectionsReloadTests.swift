import Observation
import XCTest
@testable import Silo

/// Home reloads on every return. Only a reload that changes a row may redraw it.
@MainActor
final class HomeSectionsReloadTests: XCTestCase {
    override func setUp() async throws {
        ResponseCache.shared.remove(CacheKey.homeSections)
    }

    func testOnlyAChangedRowIsPublished() async throws {
        var position = 60.0
        // Decoded each time, as every response is.
        let viewModel = HomeViewModel(fetchHomeSections: { try Self.response(position: position) })
        await viewModel.loadSections()
        XCTAssertEqual(viewModel.sections.map(\.id), ["continue"])

        let unchanged = observeSections(of: viewModel)
        await viewModel.loadSections()
        XCTAssertFalse(unchanged.fired)

        let changed = observeSections(of: viewModel)
        position = 120
        await viewModel.loadSections()
        XCTAssertTrue(changed.fired)
        XCTAssertEqual(viewModel.sections.first?.items.first?.positionSeconds, 120)
    }

    private func observeSections(of viewModel: HomeViewModel) -> ObservationFlag {
        let flag = ObservationFlag()
        withObservationTracking {
            _ = viewModel.sections
        } onChange: {
            flag.fired = true
        }
        return flag
    }

    private nonisolated static func response(position: Double) throws -> SectionsResponse {
        let json = """
        {"sections": [{
            "id": "continue", "sectionType": "continue_watching", "title": "Continue Watching",
            "titleKey": "home.section.continue_watching", "titleArgs": {"library": "Movies"},
            "items": [{
                "contentId": "movie:heat", "type": "movie", "title": "Heat",
                "positionSeconds": \(position), "durationSeconds": 7200
            }]
        }]}
        """
        return try JSONDecoder().decode(SectionsResponse.self, from: Data(json.utf8))
    }
}

private final class ObservationFlag: @unchecked Sendable {
    var fired = false
}
