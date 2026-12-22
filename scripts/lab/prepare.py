"""Instrument a temporary copy of SiloTV. Run via scripts/tvos-lab.sh."""

import shutil
from pathlib import Path

root = Path("iosApp")
lab = Path(__file__).resolve().parent
assert (root.parent / ".silo-test-copy").is_file()
assert not (root / "iosApp/tvOS/Lab.swift").exists()


def replace(name, old, new, start=""):
    p = root / "iosApp" / name
    s = p.read_text()
    i = s.index(old, s.index(start))
    p.write_text(s[:i] + new + s[i + len(old) :])


def trackBody(file, key, start=""):
    opening = "var body: some View {"
    replace(
        file,
        opening,
        opening + '\n        let _ = LabStats.shared.hit("' + key + '")',
        start,
    )


shutil.copy(lab / "Lab.swift", root / "iosApp/tvOS/Lab.swift")
(root / "LabUI").mkdir(exist_ok=True)
shutil.copy(lab / "LabUI.swift", root / "LabUI")
replace(
    "iOSApp.swift",
    "        ContentView()",
    """        #if os(tvOS)
        if CommandLine.arguments.contains("-lab") { LabScreen() } else { ContentView() }
        #else
        ContentView()
        #endif""",
)
replace(
    "Components/Images/PosterImageCache.swift",
    "session.urlCache = nil",
    """session.urlCache = nil
                if CommandLine.arguments.contains("-lab") { session.protocolClasses = [LabArtwork.self] }""",
)
replace(
    "Components/MediaRow.swift",
    "let item = items[index]",
    """let item = items[index]
            LabStats.shared.mark(item.contentId)
            let labT = CACurrentMediaTime()
            defer { LabStats.shared.elapsed("focusHandler", labT) }""",
)
replace(
    "Components/MediaRow.swift",
    "private func warmCards(after index: Int) {",
    """private func warmCards(after index: Int) {
        let labT = CACurrentMediaTime()
        defer { LabStats.shared.elapsed("warmCards", labT) }""",
)
replace(
    "Components/Images/AsyncImageView.swift",
    "private func resolveArtwork(drawnAt pointSize: CGSize) -> ResolvedArtwork {",
    """private func resolveArtwork(drawnAt pointSize: CGSize) -> ResolvedArtwork {
        let labT = CACurrentMediaTime()
        defer { LabStats.shared.elapsed("resolveImage", labT) }""",
)
replace(
    "tvOS/Components/TVCollectionsRow.swift",
    "            lastFocusedKey = key",
    "            LabStats.shared.mark(key)\n            lastFocusedKey = key",
)
replace(
    "tvOS/Screens/Components/TVCatalogGrid.swift",
    ".focusScope(gridFocusNamespace)",
    ".focusScope(gridFocusNamespace)\n        .onChange(of: focusedItemId) { _, id in if let id { LabStats.shared.mark(id) } }",
)
for f, k, anchor in [
    (
        "tvOS/Components/TVCollectionsRow.swift",
        "collectionRow",
        "struct TVCollectionsRow: View",
    ),
    (
        "tvOS/Screens/Components/TVCollectionPosterCard.swift",
        "collectionCard",
        "struct TVCollectionPosterCard: View",
    ),
    ("Components/MediaCard.swift", "poster", "struct MediaCard: View"),
    ("Components/MediaCard.swift", "caption", "struct TVMediaCardCaption: View"),
    ("Components/EpisodeThumbCard.swift", "thumb", "struct EpisodeThumbCard: View"),
    ("Components/Images/AsyncImageView.swift", "image", "struct AsyncImageView: View"),
    ("Components/MediaRow.swift", "row", "struct MediaRow: View"),
    (
        "tvOS/Components/TVSkylineSectionFeed.swift",
        "feed",
        "struct TVSkylineSectionFeed: View",
    ),
    (
        "tvOS/Screens/Components/TVMediaCard.swift",
        "gridCard",
        "struct TVMediaCard: View",
    ),
    (
        "tvOS/Screens/Components/TVCatalogGrid.swift",
        "grid",
        "struct TVCatalogGrid: View",
    ),
]:
    trackBody(f, k, anchor)
replace(
    "Navigation/AppRouter.swift",
    "    func navigate(to route: Route) {",
    r"""    func navigate(to route: Route) {
        #if os(tvOS)
        if CommandLine.arguments.contains("-labScope") {
            if case let .libraryCollection(_, collectionId, _, _, scope) = route {
                NotificationCenter.default.post(name: Notification.Name("RouteTest"), object: "\(collectionId) \(scope?.rawValue ?? "none")")
            }
            return
        }
        #endif""",
)
proj = root / "project.yml"
text = proj.read_text().replace(
    "\nschemes:\n",
    """
  LabUI:
    type: bundle.ui-testing
    platform: tvOS
    sources: [LabUI]
    dependencies:
      - target: SiloTV
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: org.siloserver.labtests
        TEST_TARGET_NAME: SiloTV
        GENERATE_INFOPLIST_FILE: YES
        SDKROOT: appletvos
        SUPPORTED_PLATFORMS: "appletvos appletvsimulator"
schemes:
  Lab:
    build:
      targets:
        SiloTV: all
        LabUI: [test]
    test:
      config: Release
      targets: [LabUI]
""",
)
proj.write_text(text)
