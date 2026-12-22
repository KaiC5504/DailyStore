import SwiftUI
import ValorantCore

struct SkinRoute: Hashable {
    let levelID: String
    let price: Int?
    var original: Int?
}

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Namespace private var zoom
    @State private var path = NavigationPath()
    /// Picked when the store loads, so a heart tap never swaps the hero under the finger.
    @State private var heroID: String?
    #if DEBUG
    @State private var showNightMarket = UserDefaults.standard.bool(forKey: "DemoNight")
    #else
    @State private var showNightMarket = false
    #endif

    var body: some View {
        NavigationStack(path: $path) {
            FitPage(minHeight: 640, refresh: { await model.refresh(force: true) }) {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    StatusBanner()
                    if let snapshot = model.snapshot {
                        store(snapshot)
                    } else if model.phase == .launching || model.phase == .loading {
                        cards(hero: Skeleton(radius: Theme.heroRadius)) {
                            ForEach(0..<3, id: \.self) { _ in Skeleton() }
                        }
                    }
                }
            }
            .background(PageBackground())
            .navigationDestination(for: SkinRoute.self) { route in
                SkinDetailView(route: route, entranceDelay: 0.45)
                    .navigationTransition(.zoom(sourceID: route.levelID, in: zoom))
            }
            .toolbarVisibility(.hidden, for: .navigationBar)
        }
        .fullScreenCover(isPresented: $showNightMarket) {
            NightMarketView { showNightMarket = false }
        }
        #if DEBUG
        .task(id: model.catalog?.clientVersion) {
            let index = UserDefaults.standard.integer(forKey: "DemoDetail")
            guard index > 0, path.isEmpty, model.catalog != nil,
                  let offers = model.snapshot?.storefront.daily, offers.indices.contains(index - 1) else { return }
            path.append(SkinRoute(levelID: offers[index - 1].itemID, price: offers[index - 1].cost))
        }
        #endif
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .eyebrow()
            HStack(alignment: .bottom, spacing: 8) {
                Text("Today’s \(Text("four").font(Theme.serif(46, italic: true)))")
                    .font(Theme.serif(46))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                if let wallet = model.snapshot?.wallet { WalletStack(wallet: wallet) }
            }
        }
        .padding(.top, 8)
    }

    @ViewBuilder
    private func store(_ snapshot: StoreSnapshot) -> some View {
        let offers = snapshot.storefront.daily.sorted { $0.cost > $1.cost }
        if let hero = offers.first(where: { $0.itemID == heroID }) ?? pickHero(offers) {
            cards(hero: HeroTile(offer: hero, zoom: zoom)) {
                ForEach(Array(offers.filter { $0.itemID != hero.itemID }.enumerated()), id: \.element.itemID) { index, offer in
                    SmallSkinTile(offer: offer, zoom: zoom)
                        .develop(delay: 0.09 + Double(index) * 0.07)
                }
            }
            .task(id: snapshot.fetchedAt) { heroID = pickHero(offers)?.itemID }
        }
        HStack(alignment: .firstTextBaseline) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text("Next four in")
                RollingCountdown(end: snapshot.dailyResetsAt)
            }
            Spacer(minLength: 8)
            Text("Resets \(StoreClock.localResetTime())")
        }
        .font(.system(size: 13))
        .foregroundStyle(Theme.textDim)
        .padding(.top, 18)
        .develop(delay: 0.3)
        if let offers = snapshot.storefront.nightMarket, let ends = snapshot.nightMarketEndsAt {
            NightMarketCapsule(toReveal: offers.filter { !model.isRevealed($0) }.count, ends: ends) {
                showNightMarket = true
            }
            .padding(.top, 14)
            .develop(delay: 0.38)
        }
        Text("Updated \(snapshot.fetchedAt.formatted(date: .abbreviated, time: .shortened)) · pull to refresh")
            .font(.caption2)
            .foregroundStyle(Theme.textFaint)
            .frame(maxWidth: .infinity)
            .padding(.top, 12)
    }

    /// The hero takes about three fifths of the height the page leaves, the small cards the rest.
    private func cards<Hero: View, Small: View>(hero: Hero, @ViewBuilder small: () -> Small) -> some View {
        let smallCards = small()
        return GeometryReader { proxy in
            let row = max(150, (proxy.size.height - 12) * 0.39)
            VStack(spacing: 12) {
                hero.frame(height: max(0, proxy.size.height - 12 - row))
                HStack(spacing: 12) { smallCards }.frame(height: row)
            }
        }
        .padding(.top, 18)
    }

    private func pickHero(_ offers: [StoreOffer]) -> StoreOffer? {
        offers.first { model.isWishlisted($0.itemID) } ?? offers.first
    }
}

/// VP in an outlined capsule beside the title, the other balances as a dim line under it.
struct WalletStack: View {
    let wallet: Wallet

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            VPPrice(amount: wallet.vp, size: 14)
                .padding(.horizontal, 13)
                .frame(height: 36)
                .overlay(Capsule().strokeBorder(Theme.hairlineStrong, lineWidth: 1))
            HStack(spacing: 10) {
                balance(wallet.radianite, Currency.radianite)
                balance(wallet.kingdomCredits, Currency.kingdomCredits)
            }
        }
        .fixedSize()
    }

    private func balance(_ amount: Int, _ currency: String) -> some View {
        HStack(spacing: 4) {
            RemoteImage(url: CurrencyIcon.url(currency))
                .frame(width: 12, height: 12)
                .opacity(0.7)
            Text(amount, format: .number)
                .font(.system(size: 12, weight: .medium).monospacedDigit())
        }
        .foregroundStyle(Theme.textDim)
    }
}

/// What a store card shows about its skin, shared by the hero and the small cards.
private struct OfferInfo {
    let name: SkinName
    let tierName: String
    let tierColor: Color
    let glow: Color
    let icon: URL?

    @MainActor
    init(_ offer: StoreOffer, model: AppModel) {
        let skin = model.catalog?.skin(offer.itemID)
        let tier = skin.flatMap { model.catalog?.tier(for: $0) }
        name = skin.map { SkinName($0.name) }
            ?? SkinName(model.catalog == nil ? "Loading…" : "New skin")
        tierName = tier?.name ?? ""
        tierColor = tier.map { Theme.tierText($0.color) } ?? Theme.textDim
        glow = model.catalog.tierColor(offer.itemID)
        icon = skin?.icon
    }
}

private struct HeroTile: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let offer: StoreOffer
    let zoom: Namespace.ID
    /// Where the finger is, from -0.5 to 0.5 on each axis; zero when nothing touches the card.
    @State private var touch = CGPoint.zero
    @State private var touching = false
    @State private var size = CGSize(width: 1, height: 1)

    var body: some View {
        let info = OfferInfo(offer, model: model)
        let wishlisted = model.isWishlisted(offer.itemID)
        ZStack(alignment: .topTrailing) {
            NavigationLink(value: SkinRoute(levelID: offer.itemID, price: offer.cost)) {
                card(info, wishlisted: wishlisted)
                    .matchedTransitionSource(id: offer.itemID, in: zoom)
            }
            .buttonStyle(PressableStyle())
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .simultaneousGesture(reduceMotion ? nil : tilt)
            HeartButton(isOn: wishlisted, size: 20) { model.toggleWishlist(offer.itemID) }
                .padding(.top, 6)
                .padding(.trailing, 8)
        }
        .rotation3DEffect(.degrees(-touch.y * 14), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
        .rotation3DEffect(.degrees(touch.x * 14), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
        .develop()
    }

    private var tilt: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let point = CGPoint(x: min(max(value.location.x / size.width, 0), 1) - 0.5,
                                    y: min(max(value.location.y / size.height, 0), 1) - 0.5)
                withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.2)) {
                    touch = point
                    touching = true
                }
            }
            .onEnded { _ in
                withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) {
                    touch = .zero
                    touching = false
                }
            }
    }

    private func card(_ info: OfferInfo, wishlisted: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text(info.tierName).eyebrow(info.tierColor)
                if wishlisted {
                    Text(" · on your wishlist")
                        .eyebrow()
                        .transition(.opacity.combined(with: .offset(x: -6)))
                }
            }
            .lineLimit(1)
            .padding(.trailing, 40)
            RemoteImage(url: info.icon)
                .padding(.vertical, 16)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .shadow(color: .black.opacity(0.55), radius: 14, y: 12)
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(info.name.collection)
                        .font(Theme.serif(30))
                        .lineHeight(.multiple(factor: 1))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)
                    if !info.name.weapon.isEmpty {
                        Text(info.name.weapon)
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textDim)
                            .padding(.top, 5)
                    }
                }
                Spacer(minLength: 0)
                VPPrice(amount: offer.cost, size: 18)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            RadialGradient(colors: [info.glow.opacity(0.22), .clear], center: UnitPoint(x: 0.5, y: 0.44),
                           startRadius: 0, endRadius: 190)
        }
        .overlay {
            RadialGradient(colors: [Theme.text.opacity(0.09), .clear],
                           center: UnitPoint(x: 0.5 + touch.x, y: 0.5 + touch.y), startRadius: 0, endRadius: 170)
                .opacity(touching ? 1 : 0)
                .allowsHitTesting(false)
        }
        .galleryCard(radius: Theme.heroRadius)
        .clipShape(.rect(cornerRadius: Theme.heroRadius))
    }
}

private struct SmallSkinTile: View {
    @Environment(AppModel.self) private var model
    let offer: StoreOffer
    let zoom: Namespace.ID

    var body: some View {
        let info = OfferInfo(offer, model: model)
        ZStack(alignment: .bottomTrailing) {
            NavigationLink(value: SkinRoute(levelID: offer.itemID, price: offer.cost)) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(info.tierName)
                        .font(.system(size: 10.5, weight: .semibold))
                        .tracking(1.05)
                        .textCase(.uppercase)
                        .foregroundStyle(info.tierColor)
                        .lineLimit(1)
                    RemoteImage(url: info.icon)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .shadow(color: .black.opacity(0.5), radius: 8, y: 8)
                    Text(info.name.collection)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                        .minimumScaleFactor(0.75)
                    Text(info.name.weapon.isEmpty ? " " : info.name.weapon)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textDim)
                    VPPrice(amount: offer.cost, size: 13)
                        .padding(.top, 6)
                }
                .padding(.horizontal, 12)
                .padding(.top, 13)
                .padding(.bottom, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .galleryCard()
                .matchedTransitionSource(id: offer.itemID, in: zoom)
            }
            .buttonStyle(PressableStyle())
            HeartButton(isOn: model.isWishlisted(offer.itemID), size: 17) { model.toggleWishlist(offer.itemID) }
        }
    }
}

private struct NightMarketCapsule: View {
    let toReveal: Int
    let ends: Date
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: "moon")
                    .font(.system(size: 18))
                Text("Night Market")
                    .font(Theme.serif(22))
                Spacer(minLength: 8)
                Text(toReveal > 0 ? "\(toReveal) to reveal · \(timeLeft(until: ends))" : "\(timeLeft(until: ends)) left")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.textDim)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textDim)
            }
            .foregroundStyle(Theme.text)
            .padding(.leading, 18)
            .padding(.trailing, 16)
            .frame(height: 56)
            .overlay(Capsule().strokeBorder(Theme.hairlineStrong, lineWidth: 1))
            .contentShape(.capsule)
        }
        .buttonStyle(PressableStyle())
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.22), value: configuration.isPressed)
    }
}

struct StatusBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch model.phase {
            case .launching, .loading:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small).tint(Theme.textDim)
                    Text(model.snapshot == nil ? "Loading your store…" : "Refreshing…")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.textDim)
                }
            case .signedOut:
                Button {
                    model.showLogin = true
                } label: {
                    Text("Sign in with Riot")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ground)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Theme.text, in: .capsule)
                }
                .buttonStyle(PressableStyle())
            case let .failed(message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.loss)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .galleryCard(radius: Theme.tileRadius)
            case .ready:
                EmptyView()
            }
            if let error = model.catalogError {
                Label(error, systemImage: "photo.badge.exclamationmark")
                    .font(.footnote)
                    .foregroundStyle(Theme.loss)
            }
        }
        .padding(.top, model.phase == .ready && model.catalogError == nil ? 0 : 12)
        .animation(.snappy, value: model.phase)
    }
}

struct WishlistHitBanner: View {
    @Environment(AppModel.self) private var model
    let hits: [WishlistHit]

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "heart.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.heart)
            VStack(alignment: .leading, spacing: 2) {
                Text(hits.count == 1 ? "In store today" : "\(hits.count) in store today")
                    .eyebrow()
                Text(hits.compactMap { model.catalog?.skin($0.levelID)?.name }.joined(separator: " · "))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .galleryCard(radius: Theme.tileRadius)
    }
}
