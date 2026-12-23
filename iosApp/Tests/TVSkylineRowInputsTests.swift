#if os(tvOS)
import XCTest
@testable import Silo

/// Which mounted feed rows a page update rebuilds.
final class TVSkylineRowInputsTests: XCTestCase {
    private func rows(
        _ titles: [String] = ["One", "Two", "Three"],
        contentFocusToken: Int = 0,
        detailReturnFocusRequest: Int = 0,
        isTopMenuFocused: Bool = false,
        language: String = "en"
    ) -> [TVSkylineRowInputs] {
        let sections = titles.enumerated().map { index, title in
            ResolvedSection(
                id: "row-\(index)", sectionType: "trending", title: title, featured: false, itemLimit: nil,
                totalCount: nil, isCustom: nil, customized: nil, items: []
            )
        }
        return sections.indices.map { index in
            TVSkylineRowInputs(
                sections: sections,
                index: index,
                contentFocusToken: contentFocusToken,
                detailReturnFocusRequest: detailReturnFocusRequest,
                isTopMenuFocused: isTopMenuFocused,
                locale: Locale(identifier: language),
                displayScale: 2
            )
        }
    }

    private func rebuilt(_ after: [TVSkylineRowInputs]) -> [Int] {
        zip(rows(), after).enumerated().compactMap { $1.0 == $1.1 ? nil : $0 }
    }

    func testMenuCrossingAndEntryClaimReachOnlyTheFirstRow() {
        XCTAssertEqual(rebuilt(rows()), [])
        XCTAssertEqual(rebuilt(rows(isTopMenuFocused: true)), [0])
        XCTAssertEqual(rebuilt(rows(contentFocusToken: 1)), [0])
    }

    func testAChangeEveryRowUsesReachesThemAll() {
        XCTAssertEqual(rebuilt(rows(detailReturnFocusRequest: 1)), [0, 1, 2])
        XCTAssertEqual(rebuilt(rows(language: "fr")), [0, 1, 2])
        // A row's callbacks look at the other rows too.
        XCTAssertEqual(rebuilt(rows(["One", "Two", "Renamed"])), [0, 1, 2])
    }
}
#endif
