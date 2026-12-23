#if os(tvOS)
import Combine
import SwiftUI
import XCTest
@testable import Silo

@MainActor
final class TVCatalogGridFooterTests: XCTestCase {
    @Observable final class Pager {
        var isLoading = false
    }

    /// Beside a grid in a spaced column, an idle footer must not leave a gap,
    /// and it has to follow the flag without its parent running again.
    func testFooterTakesNoSpaceUntilItsOwnFlagIsSet() async throws {
        let pager = Pager()
        let renderer = ImageRenderer(content: VStack(spacing: 32) {
            Color.white.frame(width: 200, height: 10)
            TVCatalogGridFooter { pager.isLoading }
        })
        XCTAssertEqual(try XCTUnwrap(renderer.cgImage).height, 10)

        let invalidated = expectation(description: "The footer picked up the loading flag")
        let observation = renderer.objectWillChange.first().sink { invalidated.fulfill() }
        defer { observation.cancel() }
        pager.isLoading = true
        await fulfillment(of: [invalidated], timeout: 2)
        XCTAssertGreaterThan(try XCTUnwrap(renderer.cgImage).height, 42)
    }
}
#endif
