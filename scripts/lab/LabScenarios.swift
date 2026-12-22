#if os(tvOS) && targetEnvironment(simulator)
import SwiftUI

struct LabEpisodeRow: View {
    @State private var active = "ep-0"
    @State private var action = "Browse"

    private static let episodes = (0..<50).map { index in
        EpisodeListItem(
            contentId: "ep-\(index)", seasonNumber: 1, episodeNumber: index + 1,
            title: LabScreen.names[index % LabScreen.names.count] + " \(index + 1)",
            overview: "The next chapter", airDate: nil, runtime: 2460,
            imdbId: nil, tmdbId: nil, tvdbId: nil,
            stillUrl: "https://fixtures.invalid/api/v2/artwork/\(index)/backdrop/w2560.def56789.jpg",
            stillThumbhash: nil, userData: nil, files: nil
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 60) {
            Text("Season 1 · \(active) · \(action)").padding(.leading, 96)
            TVEpisodeRail(
                episodes: Self.episodes,
                onSelect: { action = "Open " + $0 },
                onPlay: { action = "Play " + $0 },
                onFocusedEpisodeChange: { id in
                    guard let id else { return }
                    active = id
                    LabStats.shared.mark(id)
                },
                currentContentId: active,
                baseCardWidth: SiloTheme.thumbnailCardWidth,
                cardHeightRatio: SiloTheme.thumbnailCardHeight / SiloTheme.thumbnailCardWidth,
                cardSpacing: 40, anchorsFocusedCard: true
            )
            .frame(height: 435)
        }
    }
}

enum LabRequests {
    // All rows contain the same IDs. The title and art identify the row.
    static func carousels(revision: Int) -> [RequestCarousel] {
        var carousels: [RequestCarousel] = []
        for row in 0..<12 {
            var results: [RequestMediaResult] = []
            for index in 0..<22 {
                let base = "https://fixtures.invalid/api/v2/artwork/\(row * 100 + index)/"
                results.append(RequestMediaResult(
                    mediaType: index.isMultiple(of: 2) ? .movie : .series, tmdbId: index + 1,
                    title: "Row \(row + 1) · Title \(index + 1) · v\(revision)", year: 2026,
                    overview: "A generated title on a lab shelf",
                    posterPath: base + "poster/w500.lab.jpg",
                    backdropPath: base + "backdrop/w1280.lab.jpg",
                    releaseDate: nil, voteAverage: 8.1,
                    availability: (index + revision).isMultiple(of: 4) ? .available : .missing,
                    libraryContentId: nil,
                    request: RequestState(
                        status: nil, state: nil, requestable: true, reason: nil, requestId: nil
                    )
                ))
            }
            if row == 1 && revision == 3 { results.removeLast(2) }
            carousels.append(RequestCarousel(
                id: "row|\(row)", title: "Category \(row + 1) · v\(revision)", results: results
            ))
        }
        if revision == 2 { carousels.removeFirst() }
        return carousels
    }
}
#endif
