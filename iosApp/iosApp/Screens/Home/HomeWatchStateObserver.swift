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
    @State private var hasObservedWatchState = false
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
                guard observesWatchState else { return }
                // Return to the server even if the socket is unavailable.
                if hasObservedWatchState { scheduleWatchStateRefresh() }
                hasObservedWatchState = true
                await HomeWatchStateRealtime.observe { scheduleWatchStateRefresh() }
            }
            .onDisappear { cancelWatchStateRefresh() }
    }

    private func scheduleWatchStateRefresh() {
        guard observesWatchState else { return }
        watchStateRefreshPending = true
        guard watchStateRefresh == nil else { return }
        let scope = watchStateScope
        watchStateRefresh = Task {
            while watchStateRefreshPending && !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(600)) } catch { return }
                guard watchStateScope == scope else { break }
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
