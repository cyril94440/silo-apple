import XCTest
@testable import Silo

/// Saved responses are decoded on first read, so everything that replaces or
/// invalidates one has to reach it before then too.
@MainActor
final class ResponseCacheSnapshotSeedTests: XCTestCase {
    private static let accountId = "6F9619FF-8B86-D011-B42D-00C04FC964FF"
    private let adult = ResponseSnapshotStore.Scope(serverId: "server-a", localAccountId: accountId, profileId: "adult")
    private let child = ResponseSnapshotStore.Scope(serverId: "server-a", localAccountId: accountId, profileId: "child")
    private let gridKey = CacheKey.browse(libraryId: 4, filterKey: "sort=title/asc")

    private final class ActiveScope {
        var value: ResponseSnapshotStore.Scope?
        init(_ value: ResponseSnapshotStore.Scope?) { self.value = value }
    }

    private func makeRoot() -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ResponseCacheSnapshotSeedTests-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        return root
    }

    private func page(total: Int) -> CatalogResponse {
        CatalogResponse(items: [], total: total, totalExact: true, hasMore: false)
    }

    /// Saves a grid page and a library list for `adult`, then returns the
    /// cache of a next launch, already seeded.
    private func relaunched(in root: URL, as active: ActiveScope) -> ResponseCache {
        ResponseSnapshotStore.store(page(total: 1), forKey: gridKey, scope: adult, in: root)
        ResponseSnapshotStore.store(
            LibrariesResponse(libraries: [Library(id: 4, name: "Movies", type: "movies", sortOrder: 0)]),
            forKey: CacheKey.userLibraries, scope: adult, in: root
        )
        let cache = ResponseCache(snapshotRoot: root, activeScope: { active.value })
        cache.seedFromSnapshots()
        return cache
    }

    private func gridTotal(_ cache: ResponseCache) -> Int? {
        cache.get(gridKey, as: CatalogResponse.self)?.total
    }

    func testDecodingAheadPutsTheSavedResponseInMemory() async {
        let cache = relaunched(in: makeRoot(), as: ActiveScope(adult))
        await cache.decodeSnapshot(for: gridKey)
        // Suspension blocks unread snapshots only, so this read is from memory.
        cache.snapshotsSuspended = true
        XCTAssertEqual(gridTotal(cache), 1)
    }

    func testDecodingAheadKeepsReplacementsAndInvalidations() async {
        let root = makeRoot()
        let replaced = relaunched(in: root, as: ActiveScope(adult))
        replaced.set(page(total: 2), for: gridKey)
        await replaced.decodeSnapshot(for: gridKey)
        XCTAssertEqual(gridTotal(replaced), 2)

        let removed = relaunched(in: root, as: ActiveScope(adult))
        removed.remove(gridKey)
        await removed.decodeSnapshot(for: gridKey)
        XCTAssertNil(gridTotal(removed))
    }

    func testSavedResponsesAreReadableAfterSeeding() {
        let cache = relaunched(in: makeRoot(), as: ActiveScope(adult))
        XCTAssertEqual(gridTotal(cache), 1)
        XCTAssertEqual(cache.get(CacheKey.userLibraries, as: LibrariesResponse.self)?.libraries.map(\.id), [4])
    }

    func testAFreshResponseReplacesAnUnreadSnapshot() {
        let cache = relaunched(in: makeRoot(), as: ActiveScope(adult))
        cache.set(page(total: 2), for: gridKey)
        XCTAssertEqual(gridTotal(cache), 2)
    }

    func testInvalidationsReachUnreadSnapshots() {
        let root = makeRoot()
        let invalidations: [@MainActor (ResponseCache) -> Void] = [
            { $0.remove(self.gridKey) },
            { $0.removeAll(withPrefix: "browse:") },
            { $0.clearMemory(withPrefix: "browse:") },
            { $0.clearMemory() },
            { $0.clearAll() },
        ]
        for (index, invalidate) in invalidations.enumerated() {
            let cache = relaunched(in: root, as: ActiveScope(adult))
            invalidate(cache)
            XCTAssertNil(gridTotal(cache), "invalidation \(index)")
        }
    }

    func testClearingOneFamilyKeepsTheOthersReadable() {
        let cache = relaunched(in: makeRoot(), as: ActiveScope(adult))
        cache.clearMemory(withPrefix: "browse:")
        XCTAssertNotNil(cache.get(CacheKey.userLibraries, as: LibrariesResponse.self))
    }

    /// The identity can change a moment before the caches are cleared.
    func testUnreadSnapshotsAreNotServedToAnotherProfileOrAfterSignOut() {
        let active = ActiveScope(adult)
        let cache = relaunched(in: makeRoot(), as: active)
        active.value = child
        XCTAssertNil(gridTotal(cache))
        cache.seedFromSnapshots()
        XCTAssertNil(gridTotal(cache))
        active.value = nil
        XCTAssertNil(gridTotal(cache))
    }

    func testUnreadSnapshotsAreNotServedDuringARemoteHandoff() {
        let cache = relaunched(in: makeRoot(), as: ActiveScope(adult))
        cache.snapshotsSuspended = true
        XCTAssertNil(gridTotal(cache))
    }

    /// An optimistic change must apply to a page only saved so far, and be
    /// saved in turn.
    func testUpdateAppliesToAnUnreadSnapshot() {
        let root = makeRoot()
        let cache = relaunched(in: root, as: ActiveScope(adult))
        cache.update(CacheKey.userLibraries, as: LibrariesResponse.self) { response in
            response = LibrariesResponse(libraries: [])
        }
        XCTAssertEqual(cache.get(CacheKey.userLibraries, as: LibrariesResponse.self)?.libraries.count, 0)

        let next = ResponseCache(snapshotRoot: root, activeScope: { self.adult })
        next.seedFromSnapshots()
        XCTAssertEqual(next.get(CacheKey.userLibraries, as: LibrariesResponse.self)?.libraries.count, 0)
    }

    /// Storing a new page can trim the oldest file, and a language change
    /// removes them all. A page offered at launch stays readable either way.
    func testAnUnreadSnapshotOutlivesItsFile() throws {
        let root = makeRoot()
        let cache = relaunched(in: root, as: ActiveScope(adult))
        cache.invalidateAllItemMetadata()
        XCTAssertTrue(ResponseSnapshotStore.load(scope: adult, in: root).isEmpty)
        XCTAssertEqual(gridTotal(cache), 1)
    }

    func testHasValueFollowsWhatGetWouldReturn() {
        let active = ActiveScope(adult)
        let cache = relaunched(in: makeRoot(), as: active)
        XCTAssertTrue(cache.hasValue(for: gridKey))
        XCTAssertFalse(cache.hasValue(for: CacheKey.homeSections))
        active.value = child
        XCTAssertFalse(cache.hasValue(for: gridKey))
        active.value = adult
        cache.remove(gridKey)
        XCTAssertFalse(cache.hasValue(for: gridKey))
    }
}
