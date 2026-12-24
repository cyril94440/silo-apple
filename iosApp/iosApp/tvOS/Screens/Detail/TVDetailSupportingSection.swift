#if os(tvOS)
import SwiftUI

/// A rail below a detail page's hero, or its season tabs. The page rebuilds
/// several times while it loads and on every episode focus move, and most of
/// those updates don't change these rails, so they are compared by the values
/// they draw and skipped. Read page state before the content closure and pass
/// it in here; actions go through `TVDetailSupportingActions`.
///
/// Use it with `.equatable()`, and only for a rail that draws something: the
/// page's stack would space around an empty one.
struct TVDetailSupportingSection<Value: Equatable, Content: View>: View, Equatable {
    /// What the rail shows.
    let value: Value
    var focusRequest = 0
    /// Whether the rail leads the supporting sections.
    var leads = false
    let locale: Locale
    @ViewBuilder let content: () -> Content

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.focusRequest == rhs.focusRequest && lhs.leads == rhs.leads
            && lhs.locale == rhs.locale && lhs.value == rhs.value
    }

    var body: some View { content() }
}

/// The supporting rails' current actions, held by reference so a rail that
/// skips a page update still calls the latest ones. Not observable: the page
/// writes it while its body runs.
///
/// Only store actions the page was given. One that captures the page itself
/// would keep this object, which the page owns, alive.
final class TVDetailSupportingActions {
    private(set) var onPersonTap: (String) -> Void = { _ in }
    private(set) var onSelectTrailer: (TrailerRailEntry) -> Void = { _ in }

    func update(
        onPersonTap: @escaping (String) -> Void,
        onSelectTrailer: @escaping (TrailerRailEntry) -> Void
    ) {
        self.onPersonTap = onPersonTap
        self.onSelectTrailer = onSelectTrailer
    }
}
#endif
