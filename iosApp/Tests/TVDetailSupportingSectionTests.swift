#if os(tvOS)
import SwiftUI
import XCTest
@testable import Silo

@MainActor
final class TVDetailSupportingSectionTests: XCTestCase {
    func testOnlyWhatTheRailDrawsRedrawsIt() {
        let english = Locale(identifier: "en")
        func section(
            _ value: [String] = ["a"], focusRequest: Int = 0, leads: Bool = false, locale: Locale? = nil
        ) -> TVDetailSupportingSection<[String], Text> {
            TVDetailSupportingSection(
                value: value, focusRequest: focusRequest, leads: leads, locale: locale ?? english
            ) { Text(verbatim: "Rail") }
        }

        let base = section()
        XCTAssertEqual(base, section())
        XCTAssertNotEqual(base, section(["a", "b"]))
        XCTAssertNotEqual(base, section(focusRequest: 1), "A focus handoff must reach the rail")
        XCTAssertNotEqual(base, section(leads: true))
        XCTAssertNotEqual(base, section(locale: Locale(identifier: "fr")))
    }

    func testAPageUpdateSkipsAnUnchangedRail() async throws {
        let counter = Counter()
        let page = Page(counter: counter)
        let window = try makeTestWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
        window.rootViewController = UIHostingController(rootView: page)
        window.isHidden = false
        defer { window.isHidden = true }
        try await waitUntil("the first render") { counter.rails == 1 && counter.pages == 1 }

        // SwiftUI may pass the first update after mounting through without
        // comparing, so the count starts after it.
        counter.model.unrelated += 1
        try await waitUntil("the first page update") { counter.pages == 2 }
        try await Task.sleep(for: .milliseconds(50))
        let drawn = counter.rails
        for pages in 3...5 {
            counter.model.unrelated += 1
            try await waitUntil("page update \(pages)") { counter.pages == pages }
        }
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(counter.rails, drawn, "An unrelated page update must not redraw the rail")

        counter.model.value += 1
        try await waitUntil("the rail update") { counter.rails == drawn + 1 }
    }

    @Observable @MainActor
    final class PageModel {
        var unrelated = 0
        var value = 0
    }

    @MainActor
    private final class Counter {
        let model = PageModel()
        var pages = 0
        var rails = 0
    }

    private struct Page: View {
        let counter: Counter

        var body: some View {
            let _ = counter.pages += 1
            let unrelated = counter.model.unrelated
            VStack {
                Text(verbatim: "\(unrelated)")
                TVDetailSupportingSection(
                    value: counter.model.value, focusRequest: 0, leads: false, locale: Locale(identifier: "en")
                ) {
                    Rail(counter: counter, onSelect: { _ = unrelated })
                }
                .equatable()
            }
        }
    }

    private struct Rail: View {
        let counter: Counter
        let onSelect: () -> Void

        var body: some View {
            let _ = counter.rails += 1
            Text(verbatim: "Rail")
        }
    }
}
#endif
