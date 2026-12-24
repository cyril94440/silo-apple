import Foundation

/// An API item shape that carries the fields the overlay badges read.
/// `BrowseItem`, `SectionItem` and `ItemDetail` declare them with the same
/// names and types, so one mapper serves all three.
protocol OverlayDataSource {
    var overlaySummary: OverlaySummary? { get }
    var ratingImdb: Double? { get }
    var ratingTmdb: Double? { get }
    var ratingRtCritic: Int? { get }
    var ratingRtAudience: Int? { get }
    var contentRating: String? { get }
    var advisoryAge: Int? { get }
    var advisorySource: String? { get }
    var year: Int? { get }
    var runtime: Int? { get }
    var originalLanguage: String? { get }
    var studios: [String]? { get }
    var networks: [String]? { get }
    var showStatus: String? { get }
}

extension BrowseItem: OverlayDataSource {}
extension SectionItem: OverlayDataSource {}
extension ItemDetail: OverlayDataSource {}

/// Maps API item shapes onto the flat `OverlayData` bag the renderer
/// reads. `from(_:)` pulls only the fields the registry uses; everything
/// else stays in the original item and is ignored.
///
/// Server-side overlays (resolution/HDR/audio/…) are sourced from
/// `OverlaySummary`. Ratings, metadata, and ribbons come from item
/// top-level fields. Anything missing falls through to `nil` and the
/// registry's `getValue` returns `nil`, hiding the badge.
extension OverlayData {

    /// Source-attributed label used on item detail, matching the web client.
    var advisoryAgeBadgeLabel: String? {
        guard let advisoryAge, advisoryAge > 0 else { return nil }
        let source: String?
        switch advisorySource?.lowercased() {
        case "commonsense": source = "Common Sense"
        case "mdblist": source = "MDBList"
        default: source = nil
        }
        return [source, "\(advisoryAge)+"].compactMap { $0 }.joined(separator: " ")
    }

    /// Only the values the badges `prefs` turns on are drawn from. Two cards
    /// whose badges look the same then compare equal, whatever else their
    /// items hold.
    func shown(by prefs: CardOverlayPrefs) -> OverlayData {
        var shown = OverlayData()
        for (id, item) in prefs.items where item.enabled {
            switch id {
            case .resolution: shown.resolution = resolution
            case .hdr: shown.hdr = hdr
            case .resolutionHdr:
                shown.resolution = resolution
                shown.hdr = hdr
            case .resolutionHdrAudio:
                shown.resolution = resolution
                shown.hdr = hdr
                shown.audio = audio
            case .audio: shown.audio = audio
            case .audioChannels: shown.audioChannels = audioChannels
            case .videoCodec: shown.videoCodec = videoCodec
            case .container: shown.container = container
            case .aspectRatio: shown.aspectRatio = aspectRatio
            case .releaseType: shown.releaseType = releaseType
            case .edition: shown.edition = edition
            case .multiAudio: shown.multiAudio = multiAudio
            case .multiSub: shown.multiSub = multiSub
            case .ratingImdb: shown.ratingImdb = ratingImdb
            case .ratingTmdb: shown.ratingTmdb = ratingTmdb
            case .ratingRt: shown.ratingRtCritic = ratingRtCritic
            case .ratingRtAudience: shown.ratingRtAudience = ratingRtAudience
            case .contentRating: shown.contentRating = contentRating
            case .advisoryAge: shown.advisoryAge = advisoryAge
            case .year: shown.year = year
            case .runtime: shown.runtime = runtime
            case .originalLanguage: shown.originalLanguage = originalLanguage
            case .studio: shown.studio = studio
            case .network: shown.network = network
            case .showStatus: shown.showStatus = showStatus
            case .imdbTop250: shown.imdbTop250 = imdbTop250
            case .rtCertifiedFresh: shown.rtCertifiedFresh = rtCertifiedFresh
            }
        }
        return shown
    }

    static func from(_ item: some OverlayDataSource) -> OverlayData {
        var data = OverlayData()
        applySummary(item.overlaySummary, into: &data)
        data.ratingImdb        = item.ratingImdb
        data.ratingTmdb        = item.ratingTmdb
        data.ratingRtCritic    = item.ratingRtCritic
        data.ratingRtAudience  = item.ratingRtAudience
        data.contentRating     = item.contentRating
        data.advisoryAge       = item.advisoryAge
        data.advisorySource    = item.advisorySource
        data.year              = item.year
        data.runtime           = item.runtime
        data.originalLanguage  = item.originalLanguage
        data.studio            = firstNonEmpty(item.studios)
        data.network           = firstNonEmpty(item.networks)
        data.showStatus        = item.showStatus
        return data
    }

    private static func applySummary(_ summary: OverlaySummary?, into data: inout OverlayData) {
        guard let summary else { return }
        data.resolution     = summary.resolution
        data.hdr            = summary.hdr
        data.audio          = summary.audio
        data.audioChannels  = summary.audioChannels
        data.videoCodec     = summary.videoCodec
        data.container      = summary.container
        data.aspectRatio    = summary.aspectRatio
        data.releaseType    = summary.releaseType
        data.edition        = summary.edition
        data.multiAudio     = summary.multiAudio
        data.multiSub       = summary.multiSub
    }

    /// The first name with something in it, trimmed, as web's
    /// `firstNonEmpty` does: the trimmed name is also the badge's value key.
    private static func firstNonEmpty(_ values: [String]?) -> String? {
        values?.lazy
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
    }
}
