import Nuke
import XCTest
@testable import Silo

final class ArtworkIdentityReuseTests: XCTestCase {
    func testRepeatedLookupsKeepTheirOwnAnswers() throws {
        let revisioned = "https://silo.test/api/v2/artwork/items/42/poster/w500.3f9a1c.webp"
        let mutable = "https://silo.test/api/v2/artwork/libraries/7/poster/w500.webp"
        for _ in 0..<2 {
            XCTAssertEqual(ArtworkCacheKey.stableImageID(for: try url(revisioned + "?exp=1&sig=a")), revisioned)
            XCTAssertEqual(
                ArtworkCacheKey.stableImageID(for: try url(revisioned + "?exp=1&sig=a&size=large")),
                revisioned + "?size=large"
            )
            XCTAssertNil(ArtworkCacheKey.stableImageID(for: try url(mutable + "?exp=1&sig=a")))
        }
    }

    @MainActor
    func testTintsFollowTheArtworkRatherThanItsSignature() async throws {
        let previous = ImagePipeline.shared
        ImagePipeline.shared = ImagePipeline { $0.imageCache = ImageCache() }
        defer { ImagePipeline.shared = previous }

        let revisioned = "https://silo.test/api/v2/artwork/items/\(UUID().uuidString)/backdrop/original.r1.webp"
        let mutable = "https://silo.test/api/v2/artwork/items/\(UUID().uuidString)/backdrop/original.webp"
        for (artwork, isShared) in [(revisioned, true), (mutable, false)] {
            let signed = try url(artwork + "?exp=1&sig=a")
            let image = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 9)).image { context in
                UIColor.orange.setFill()
                context.fill(CGRect(x: 0, y: 0, width: 16, height: 9))
            }
            ImagePipeline.shared.cache[PosterImageCache.paletteSampleRequest(for: signed)] = ImageContainer(image: image)
            let sampled = await HeroBackdropPalette.tints(for: signed)

            XCTAssertNotNil(sampled)
            XCTAssertEqual(HeroBackdropPalette.cachedTints(for: signed), sampled)
            // Artwork replaced in place may have new colors under a new signature.
            XCTAssertEqual(
                HeroBackdropPalette.cachedTints(for: try url(artwork + "?exp=2&sig=b")),
                isShared ? sampled : nil
            )
        }
    }

    @MainActor
    func testTintsAreSampledFromTheDecodeTheScreenDraws() async throws {
        let previous = ImagePipeline.shared
        ImagePipeline.shared = ImagePipeline { $0.imageCache = ImageCache() }
        defer { ImagePipeline.shared = previous }

        let backdrop = try url("https://silo.test/api/v2/artwork/items/\(UUID().uuidString)/backdrop/w2560.r1.webp")
        let request = try XCTUnwrap(
            PosterImageCache.displayRequest(url: backdrop, pointSize: CGSize(width: 1229, height: 756), scale: 1)
        )
        let image = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 9)).image { context in
            UIColor.orange.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 16, height: 9))
        }
        // The only copy there is: any other request would fail.
        ImagePipeline.shared.cache[request] = ImageContainer(image: image)

        let sampled = await HeroBackdropPalette.tints(for: backdrop, drawnWith: request)

        XCTAssertNotNil(sampled)
        XCTAssertEqual(HeroBackdropPalette.cachedTints(for: backdrop), sampled)
    }

    private func url(_ value: String) throws -> URL {
        try XCTUnwrap(URL(string: value))
    }
}
