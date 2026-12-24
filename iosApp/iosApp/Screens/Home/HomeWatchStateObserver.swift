import SwiftUI

/// Reloads Home when watch state changes while Home is the page on screen.
///
/// Apart from `HomeView` so the navigation path, the player and the realtime
/// scope are read here: a push or a pop then updates this modifier instead of
/// rebuilding every Home row during the transition.
struct HomeWatchStateObserver: ViewModifier {
    /// Not a closure: menu focus rebuilds Home, and a new closure each time
    /// would run this body, which reads the session owner from the keychain.
    let viewModel: HomeViewModel

    @State private var watchStateRefresh: Task<Void, Never>?
    @State private var watchStateRefreshPending = false
    @State private var watch = Watch.notStarted
    #if os(macOS)
    @State private var watchStateWindowVisible = false
    #endif
    @Environment(AppRouter.self) private var router
    @Environment(\.scenePhase) private var scenePhase

    private var observesWatchState: Bool {
        guard scenePhase == .active, router.path.isEmpty, router.presentedPlayer == nil else { return false }
        #if os(iOS)
        return router.presentedItemDetail == nil
        #elseif os(macOS)
        return watchStateWindowVisible
        #else
        return true
        #endif
    }

    private struct WatchStateScope: Equatable {
        let serverID: String?
        let owner: SessionOwner?
        let credential: CredentialOwnerSnapshot
    }

    private enum Watch: Equatable {
        /// Home just appeared, and reads the server itself.
        case notStarted
        case running(WatchStateScope)
        /// Home stayed mounted under a cover or in the background.
        case interrupted
    }

    private var watchStateScope: WatchStateScope? {
        guard observesWatchState else { return nil }
        return WatchStateScope(serverID: ServerRegistry.shared.activeServerId, owner: SessionOwner.current(),
                               credential: TokenStore.shared.ownerSnapshot)
    }

    func body(content: Content) -> some View {
        content
            .onReceive(NotificationCenter.default.publisher(for: .homeSectionsShouldRefresh)) { _ in
                scheduleWatchStateRefresh()
            }
            #if os(macOS)
            .background(MacWindowVisibilityReader { watchStateWindowVisible = $0 })
            #endif
            .task(id: watchStateScope) {
                cancelWatchStateRefresh()
                guard let scope = watchStateScope else {
                    if watch != .notStarted { watch = .interrupted }
                    return
                }
                // Return to the server even if the socket is unavailable. The
                // same scope arrives twice as Home appears.
                if watch != .notStarted, watch != .running(scope) { scheduleWatchStateRefresh() }
                watch = .running(scope)
                await HomeWatchStateRealtime.observe { scheduleWatchStateRefresh() }
            }
            .onDisappear {
                cancelWatchStateRefresh()
                watch = .notStarted
            }
    }

    private func scheduleWatchStateRefresh() {
        guard observesWatchState else { return }
        watchStateRefreshPending = true
        guard watchStateRefresh == nil else { return }
        watchStateRefresh = Task {
            while watchStateRefreshPending && !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(600)) } catch { return }
                // Read as whoever owns the session now: a phone's playback
                // profile can end during the wait.
                guard observesWatchState else { break }
                watchStateRefreshPending = false
                StartupContentPrefetcher.invalidateHomeSectionsInFlight()
                await viewModel.loadSections()
            }
            if !Task.isCancelled { watchStateRefresh = nil }
        }
    }

    private func cancelWatchStateRefresh() {
        watchStateRefresh?.cancel()
        watchStateRefresh = nil
        watchStateRefreshPending = false
    }
}
