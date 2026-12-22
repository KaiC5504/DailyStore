import SwiftUI
import ValorantCore

struct BundlesView: View {
    @Environment(AppModel.self) private var model
    @Namespace private var zoom
    @State private var path = NavigationPath()

    var body: some View {
        let bundles = model.snapshot?.storefront.bundles ?? []
        NavigationStack(path: $path) {
            FitPage(minHeight: CGFloat(110 + bundles.count * 170), refresh: { await model.refresh(force: true) }) {
                VStack(alignment: .leading, spacing: 14) {
                    ScreenTitle(kicker: "Featured", title: "Bundles")
                        .padding(.top, 8)
                    if let snapshot = model.snapshot, !bundles.isEmpty {
                        ForEach(Array(bundles.enumerated()), id: \.element.id) { index, bundle in
                            NavigationLink(value: bundle) {
                                BundleCard(bundle: bundle, ends: snapshot.bundleEndsAt(bundle))
                                    .matchedTransitionSource(id: bundle.id, in: zoom)
                            }
                            .buttonStyle(PressableStyle())
                            .frame(maxHeight: 340)
                            .develop(delay: Double(index) * 0.09)
                        }
                    } else {
                        ContentUnavailableView("No bundles loaded", systemImage: "shippingbox",
                                               description: Text("Pull down to refresh."))
                            .frame(maxHeight: .infinity)
                    }
                }
            }
            .background(PageBackground())
            .navigationDestination(for: FeaturedBundle.self) { bundle in
                BundleDetailView(bundle: bundle)
                    .navigationTransition(.zoom(sourceID: bundle.id, in: zoom))
            }
            .navigationDestination(for: SkinRoute.self) { route in
                SkinDetailView(route: route)
            }
            .toolbarVisibility(.hidden, for: .navigationBar)
        }
        #if DEBUG
        .task(id: model.catalog?.clientVersion) {
            let index = UserDefaults.standard.integer(forKey: "DemoBundle") - 1
            guard path.isEmpty, model.catalog != nil, bundles.indices.contains(index) else { return }
            path.append(bundles[index])
        }
        #endif
    }
}

private struct BundleCard: View {
    @Environment(AppModel.self) private var model
    let bundle: FeaturedBundle
    let ends: Date

    var body: some View {
        let info = model.catalog?.bundle(bundle.dataAssetID)
        ZStack(alignment: .bottomLeading) {
            BundleArt(bundle: bundle, info: info)
            LinearGradient(stops: [.init(color: .clear, location: 0.35), .init(color: Theme.ground.opacity(0.94), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(timeLeft(until: ends)) left").eyebrow()
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(info?.name ?? model.catalog?.collectionName(of: bundle) ?? "New bundle")
                        .font(Theme.serif(38))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                    if let cost = bundle.discountedCost ?? bundle.baseCost {
                        VPPrice(amount: cost, size: 17, original: bundle.baseCost)
                            .fixedSize()
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(.rect(cornerRadius: Theme.heroRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.heroRadius).strokeBorder(Theme.hairline, lineWidth: 1))
    }
}

/// The bundle banner, or its first skin while valorant-api.com hasn't published the new bundle yet.
struct BundleArt: View {
    @Environment(AppModel.self) private var model
    let bundle: FeaturedBundle
    let info: BundleInfo?
    var height: CGFloat?

    var body: some View {
        if let art = info?.art {
            BannerImage(url: art, height: height)
        } else {
            let skin = bundle.items.first { $0.kind == .skin }.flatMap { model.catalog?.skin($0.itemID) }
            let color = skin.map { model.catalog.tierColor($0.levelID) } ?? Theme.fallbackTier
            ZStack {
                Theme.surface
                RadialGradient(colors: [color.opacity(0.3), .clear], center: .init(x: 0.5, y: 0.4),
                               startRadius: 8, endRadius: 220)
                RemoteImage(url: skin?.icon)
                    .padding(.horizontal, 36)
                    .padding(.top, 20)
                    .padding(.bottom, 64)
                    .shadow(color: .black.opacity(0.5), radius: 14, y: 12)
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)
        }
    }
}

struct BundleDetailView: View {
    @Environment(AppModel.self) private var model
    let bundle: FeaturedBundle

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                VStack(alignment: .leading, spacing: 0) {
                    if bundle.items.isEmpty {
                        Text("Riot didn't list the contents of this bundle.")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textDim)
                            .padding(.top, 18)
                    }
                    ForEach(Array(bundle.items.enumerated()), id: \.offset) { index, item in
                        row(item).develop(delay: 0.12 + Double(min(index, 7)) * 0.07)
                    }
                }
                .padding(.horizontal, Theme.gutter)
            }
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .ignoresSafeArea(edges: .top)
        .background(PageBackground())
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        let info = model.catalog?.bundle(bundle.dataAssetID)
        return ZStack(alignment: .bottomLeading) {
            BundleArt(bundle: bundle, info: info, height: 360)
            LinearGradient(stops: [.init(color: .clear, location: 0.3), .init(color: Theme.ground, location: 1)],
                           startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 2) {
                if let ends = model.snapshot?.bundleEndsAt(bundle) {
                    Text("\(timeLeft(until: ends)) left").eyebrow()
                }
                Text(info?.name ?? model.catalog?.collectionName(of: bundle) ?? "New bundle")
                    .font(Theme.serif(52))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let cost = bundle.discountedCost ?? bundle.baseCost {
                    VPPrice(amount: cost, size: 20, original: bundle.baseCost)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 14)
        }
    }

    @ViewBuilder private func row(_ item: BundleItem) -> some View {
        if item.kind == .skin {
            let skin = model.catalog?.skin(item.itemID)
            NavigationLink(value: SkinRoute(levelID: item.itemID, price: item.discountedPrice, original: item.basePrice)) {
                rowBody(item, name: skin?.name, icon: skin?.icon, owned: model.isOwned(item.itemID))
            }
            .buttonStyle(RowPressStyle())
        } else {
            let info = model.catalog?.item(item.itemID)
            rowBody(item, name: info?.name, icon: info?.icon, owned: false)
        }
    }

    private func rowBody(_ item: BundleItem, name: String?, icon: URL?, owned: Bool) -> some View {
        let isNew = name == nil
        return HStack(spacing: 14) {
            Group {
                if isNew {
                    Image(systemName: "sparkles")
                        .font(.system(size: 22))
                        .foregroundStyle(Theme.newItem)
                } else {
                    RemoteImage(url: icon)
                }
            }
            .frame(width: 104, height: 50)
            VStack(alignment: .leading, spacing: 3) {
                Text(name ?? "New item")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(2)
                HStack(spacing: 0) {
                    Text(kindLabel(item.kind)).foregroundStyle(Theme.textDim)
                    if isNew {
                        Text(" · details coming soon").foregroundStyle(Theme.newItem)
                    } else if owned {
                        Text(" · owned").foregroundStyle(Theme.owned)
                    }
                }
                .font(.system(size: 12.5))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 8)
            if item.discountedPrice == 0 && item.basePrice > 0 {
                Text("Free")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.win)
            } else {
                VPPrice(amount: item.discountedPrice, size: 14, original: item.basePrice)
                    .fixedSize()
            }
        }
        .frame(minHeight: 78)
        .contentShape(.rect)
        .hairlineBelow()
    }

    private func kindLabel(_ kind: ItemKind) -> String {
        switch kind {
        case .skin: "Weapon skin"
        case .buddy: "Gun buddy"
        case .spray: "Spray"
        case .card: "Player card"
        case .title: "Player title"
        case .flex: "Flex"
        case .other: "Item"
        }
    }
}

/// Wide art cropped to fill a fixed-height slot. The image sits in an overlay so its
/// natural width can't widen the layout, which a plain `.fill` frame does.
struct BannerImage: View {
    let url: URL?
    var height: CGFloat?

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .overlay { RemoteImage(url: url, contentMode: .fill) }
            .clipped()
    }
}

extension Catalog {
    /// Riot names bundle skins "<Collection> <Weapon>", so the shared prefix stands in for a
    /// bundle name that valorant-api.com hasn't published yet.
    func collectionName(of bundle: FeaturedBundle) -> String? {
        let names = bundle.items.filter { $0.kind == .skin }.compactMap { skin($0.itemID)?.name.split(separator: " ") }
        guard names.count > 1, var prefix = names.first else { return nil }
        for words in names.dropFirst() {
            prefix = zip(prefix, words).prefix(while: { $0.0 == $0.1 }).map { $0.0 }
        }
        return prefix.isEmpty ? nil : prefix.joined(separator: " ")
    }
}
