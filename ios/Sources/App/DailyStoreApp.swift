import SwiftUI

@main
struct DailyStoreApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Skin art is large and re-requested on every screen; AsyncImage goes through the shared cache.
        URLCache.shared = URLCache(memoryCapacity: 64 << 20, diskCapacity: 400 << 20)
        #if DEBUG
        // Font.custom falls back to the system font without a word, so a font dropped from the
        // bundle would only show as "nothing changed". This stops the CI launch screenshot instead.
        assert(UIFont(name: "InstrumentSerif-Regular", size: 12) != nil, "Instrument Serif is not in the bundle")
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(model.matches)
                .preferredColorScheme(.dark)
                .tint(Theme.text)
                .task { await model.start() }
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    case .active: Task { await model.resume() }
                    case .background: AppModel.scheduleBackgroundRefresh()
                    default: break
                    }
                }
                .sheet(isPresented: $model.showLogin) {
                    LoginView { cookies in Task { await model.signIn(cookies: cookies) } }
                }
        }
        .backgroundTask(.appRefresh(AppModel.refreshTaskID)) {
            await AppModel.backgroundRefresh()
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var tab: AppTab = AppTab(rawValue: UserDefaults.standard.string(forKey: "DemoTab") ?? "") ?? .today

    enum AppTab: String { case today, bundles, matches, wishlist, settings }

    var body: some View {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "DemoWidgets") {
            NavigationStack { WidgetGallery() }
        } else {
            tabs
        }
        #else
        tabs
        #endif
    }

    private var tabs: some View {
        TabView(selection: $tab) {
            Tab(value: AppTab.today) { TodayView() } label: { outline("Today", "bag") }
                // The Night Market lives behind the bar on Today; its unrevealed cards still count here.
                .badge(model.snapshot?.storefront.nightMarket.map { offers in
                    offers.filter { !model.isRevealed($0) }.count
                } ?? 0)
            Tab(value: AppTab.bundles) { BundlesView() } label: { outline("Bundles", "square.stack.3d.up") }
            Tab(value: AppTab.matches) { MatchesView() } label: { outline("Matches", "scope") }
            Tab(value: AppTab.wishlist) { WishlistView() } label: { outline("Wishlist", "heart") }
                .badge(model.wishlistHits.count)
            Tab(value: AppTab.settings) { SettingsView() } label: { outline("Settings", "slider.horizontal.3") }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .background(Theme.ground)
    }

    /// TabView swaps in each symbol's .fill variant on iOS; the Gallery bar keeps them outlined.
    private func outline(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol).environment(\.symbolVariants, .none)
    }
}
