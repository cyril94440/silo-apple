#if os(tvOS)
import SwiftUI

// Instrumented simulator fixture only. No account, external requests or media.
final class LabArtwork: URLProtocol {
    static let images: [Data] = (0..<24).map { index in
        let backdrop = index >= 12
        let size = backdrop ? CGSize(width: 2560, height: 1440) : CGSize(width: 500, height: 750)
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        return UIGraphicsImageRenderer(size: size, format: f).jpegData(withCompressionQuality: 0.85) { r in
            let ctx = r.cgContext
            let hue = CGFloat((index * 7) % 12) / 12
            let colors = [
                UIColor(hue: hue, saturation: 0.72, brightness: 0.34, alpha: 1).cgColor,
                UIColor(hue: hue + 0.08, saturation: 0.54, brightness: 0.92, alpha: 1).cgColor,
            ]
            ctx.drawLinearGradient(
                CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: nil)!,
                start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            for k in 0...12 {
                let d = size.width * (0.25 + 0.08 * CGFloat(k))
                ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.25).cgColor)
                ctx.setLineWidth(size.width / 105)
                ctx.strokeEllipse(
                    in: CGRect(x: size.width * 0.72 - d / 2, y: size.height * 0.43 - d / 2, width: d, height: d))
            }
            ("\(1 + index % 12)" as NSString).draw(
                at: CGPoint(x: size.width * 0.08, y: size.height * 0.63),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: size.width * 0.29, weight: .heavy),
                    .foregroundColor: UIColor.white,
                ])
        }
    }
    override class func canInit(with request: URLRequest) -> Bool { request.url?.host == "fixtures.invalid" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let url = request.url!
        let n = Int(url.pathComponents[4]) ?? 0
        let data = Self.images[n % 12 + (url.path.contains("/backdrop/") ? 12 : 0)]
        let resp = URLResponse(
            url: url, mimeType: "image/jpeg", expectedContentLength: data.count, textEncodingName: nil)
        client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

@MainActor final class LabStats {
    static let shared = LabStats()
    var counts: [String: Int] = [:]
    var costs: [String: [Int]] = [:]
    var focus: [String] = []
    var link: CADisplayLink?
    var previous: CFTimeInterval?
    var start = CACurrentMediaTime()
    var lastFocus = CACurrentMediaTime()
    var events = [[String: Any]]()
    let logfile: URL = {
        guard let value = ProcessInfo.processInfo.environment["SILO_LAB_RUN"],
              let id = UUID(uuidString: value) else { fatalError("Missing simulator run ID") }
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("lab-\(id.uuidString).json")
    }()
    func hit(_ key: String) { counts[key, default: 0] += 1 }
    func elapsed(_ key: String, _ origin: CFTimeInterval) {
        costs[key, default: []].append(Int((CACurrentMediaTime() - origin) * 1e6))
    }
    func mark(_ key: String) {
        let now = CACurrentMediaTime()
        lastFocus = now
        focus.append(key)
        events.append(["ms": Int((now - start) * 1000), "key": key, "counts": counts])
    }
    func begin() {
        guard link == nil else { return }
        start = CACurrentMediaTime()
        link = CADisplayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)
        Timer.scheduledTimer(withTimeInterval: 0.45, repeats: true) { _ in
            Task { @MainActor in
                if CACurrentMediaTime() - self.lastFocus > 0.36 { self.flush() }
            }
        }
    }
    // The sample window follows focus, not a continuous frame rate.
    @objc func tick(_ l: CADisplayLink) {
        if let previous, CACurrentMediaTime() - lastFocus < 0.32 {
            costs["frame", default: []].append(Int((l.timestamp - previous) * 1e6))
        }
        previous = l.timestamp
    }
    func flush() {
        let payload: [String: Any] = ["focus": focus, "events": events, "counts": counts, "us": costs]
        do {
            try JSONSerialization.data(withJSONObject: payload, options: .sortedKeys).write(
                to: logfile, options: .atomic)
        } catch {
            fatalError("Could not save lab results. \(error)")
        }
    }
}

struct LabScreen: View {
    @State private var scope: LibraryVideoScope? = .movie
    @State private var lastRoute = "Ready"
    @State private var router = AppRouter()
    static let names = [
        "Aurora", "Arches", "Solstice", "Mirage", "Delta", "Oxygen", "Prism", "Afterglow", "Glacier", "Orbit",
        "Sundial", "Horizon",
    ]
    static func item(_ i: Int, episode: Bool = false, updated: Bool = false) -> BrowseItem {
        let url = "https://fixtures.invalid/api/v2/artwork/\(i)/"
        let name = names[i % names.count] + " \(i+1)"
        var fields: [String: Any] = [
            "contentId": "id-\(i)", "type": episode ? "episode" : "movie", "title": updated ? "Updated card" : name,
            "year": 1995 + i % 29, "genres": ["Drama", "Adventure"], "ratingImdb": 7.6, "runtime": 98,
            "contentRating": "PG",
            "overview": "A journey across a changing landscape. The travelers find a different way home.",
            "posterUrl": url + "poster/w500.abcd1234.jpg?exp=1000&sig=testvalue",
            "backdropUrl": url + "backdrop/w2560.def56789.jpg?exp=1000&sig=testvalue",
            "userState": ["played": i % 8 == 3, "isFavorite": false, "inWatchlist": false],
        ]
        if episode {
            fields["seriesId"] = "series-\(i)"
            fields["seriesTitle"] = name
            fields["seasonNumber"] = 1
            fields["episodeNumber"] = i + 1
        }
        return try! JSONDecoder().decode(BrowseItem.self, from: JSONSerialization.data(withJSONObject: fields))
    }
    static let sections = (0..<12).map { row in
        let items = (0..<20).map { col in
            SectionItem(
                browseItem: item(row * 20 + col, episode: row == 1),
                positionSeconds: row == 0 ? Double(200 + (col % 8) * 350) : nil,
                durationSeconds: row == 0 ? 6400 : nil)
        }
        return ResolvedSection(
            id: "row-\(row)", sectionType: row == 0 ? "continue_watching" : row == 1 ? "next_up" : "recently_added",
            title: [
                "Continue Watching", "Next Up", "Recently Added", "Popular", "Because You Watched",
                "In the Spotlight",
            ][row % 6],
            featured: false, itemLimit: 20, totalCount: 40, isCustom: nil, customized: nil, items: items)
    }
    static let collections = (0..<3).map { row in
        let cards = (0..<20).map { index in
            let i = row * 20 + index
            let media = item(i)
            return SectionCollectionCard(
                id: "collection-\(i)", source: .library(libraryId: 1), title: "Collection \(i+1)",
                posterUrl: media.posterUrl, backdropUrl: media.backdropUrl, itemCount: i + 2)
        }
        return ResolvedSection(
            id: "collections-\(row)", sectionType: ResolvedSection.collectionPostersType,
            title: "Collections \(row+1)",
            featured: false, itemLimit: 20, totalCount: 20, isCustom: nil, customized: nil, items: [],
            collections: cards, libraryId: 1)
    }
    static let gridItems = (0..<601).map { item($0) }
    var body: some View {
        Group {
            if CommandLine.arguments.contains("-labSettings") {
                TVSettingsView()
            } else if CommandLine.arguments.contains("-labEpisodes") {
                LabEpisodeRow()
            } else if CommandLine.arguments.contains("-labDiscovery") {
                TVRequestsPage(mode: .hub, focusRequest: 1)
            } else if CommandLine.arguments.contains("-labMutation") || CommandLine.arguments.contains("-labThumbMutation") {
                LabMutation(thumb: CommandLine.arguments.contains("-labThumbMutation"))
            } else if CommandLine.arguments.contains("-labScope") {
                VStack {
                    Text(lastRoute).font(.title)
                    TVCollectionsRow(section: Self.collections[0], prefersDefaultFocusOnFirstItem: true)
                        .environment(\.browseMediaScope, scope)
                }.onReceive(NotificationCenter.default.publisher(for: Notification.Name("RouteTest"))) { note in
                    lastRoute = note.object as? String ?? "none"
                    scope = scope == .movie ? .series : nil
                }
            } else if CommandLine.arguments.contains("-labCollections") {
                TVSkylineSectionFeed(
                    sections: Self.collections, onTopMenuFocusRequest: nil, onItemTap: { _, _, _ in },
                    onExploreAll: { _ in })
            } else if CommandLine.arguments.contains("-labGrid") {
                ScrollView {
                    TVCatalogGrid(
                        items: Self.gridItems, isLoading: false, hasMore: false, onItemTap: { _ in },
                        onNearEnd: { _ in }, prefersDefaultFocusOnFirstItem: true
                    )
                    .padding(.horizontal, SiloTheme.safePadding).padding(.vertical, 60)
                }
            } else {
                TVSkylineSectionFeed(
                    sections: Self.sections, onTopMenuFocusRequest: nil, onItemTap: { _, _, _ in },
                    onExploreAll: { _ in })
            }
        }
        .background(Color.black.ignoresSafeArea())
        .environment(router)
        .environmentObject(OverlayPrefsStore.shared)
        .preferredColorScheme(.dark)
        .onAppear { LabStats.shared.begin() }
    }
}

/// Replace an action without changing IDs, then update, remove and reorder items.
struct LabMutation: View {
    @State private var owner = TVRowRestoration.Owner()
    @State private var ids = Array(0..<12)
    @State private var revision = 0
    @State private var label = "Ready"
    @State private var request = 0
    @State private var selected = -1
    let thumb: Bool

    var body: some View {
        let generation = revision
        let cards = ids.map { i in
            SectionItem(
                browseItem: LabScreen.item(i, updated: i == selected && generation >= 2),
                positionSeconds: i == selected && generation >= 2 ? 5250 : 650, durationSeconds: 6400)
        }
        let gate = TVRowRestoration(owner: owner, sectionId: "probe")
        VStack(alignment: .leading, spacing: 20) {
            Text(label).font(.title2).padding(.horizontal, 120).accessibilityIdentifier("report")
            MediaRow(
                title: "Selection", items: cards,
                onItemTap: { key in
                    guard revision == generation else {
                        label = "STALE ACTION"
                        return
                    }
                    guard let i = Int(key.dropFirst(3)) else { return }
                    revision += 1
                    label = "Action \(revision) on \(key)"
                    if generation == 1 { selected = i }
                    if generation == 2 { ids.removeAll { $0 == i } }
                    if generation == 3 {
                        ids.removeAll { $0 == i }
                        ids.insert(i, at: 1)
                    }
                    if generation == 4 { request += 1 }
                }, onExploreAll: { label = "Explore \(generation)" }, showProgress: true,
                layout: thumb ? .thumbnail : .poster, usesProvidedThumbnailTapAction: true,
                prefersDefaultFocusOnFirstItem: true,
                focusRequest: request, focusRequestItemId: "id-9",
                onRemoveFromContinueWatching: { item in
                    ids.removeAll { item.contentId == "id-\($0)" }
                    label = "Removed \(item.contentId)"
                },
                onSetWatched: { item, state in
                    label = "Watched \(item.contentId) \(state)"
                    return true
                }, onItemFocus: { _ in gate.claim() }, focusRestorationOwner: gate)
        }
        .onAppear { gate.claim() }
    }
}
#endif
