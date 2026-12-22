import SwiftUI
import ValorantCore

struct WishlistView: View {
    @Environment(AppModel.self) private var model
    #if DEBUG
    @State private var query = UserDefaults.standard.string(forKey: "DemoSearch") ?? ""
    #else
    @State private var query = ""
    #endif

    /// Un-hearted here, kept as dimmed rows until the tab is left so a mistaken tap is easy to undo.
    @State private var removed: Set<String> = []
    @FocusState private var searching: Bool

    private var results: [SkinInfo] {
        guard let catalog = model.catalog else { return [] }
        let words = query.lowercased().split(separator: " ")
        guard !words.isEmpty else { return [] }
        return catalog.skins.values
            .filter { skin in
                let name = skin.name.lowercased()
                return words.allSatisfy { name.contains($0) }
            }
            .sorted { $0.name < $1.name }
    }

    private var resultsSummary: String {
        let owned = results.filter { model.isOwned($0.levelID) }.count
        let count = results.count == 1 ? "1 skin" : "\(results.count) skins"
        return owned == 0 ? count : "\(count) · \(owned) owned"
    }

    /// Today's hits first, then by name.
    private var saved: [SkinInfo] {
        let today = Set(model.wishlistHits.map { $0.levelID.lowercased() })
        return model.wishlist.union(removed).compactMap { model.catalog?.skin($0) }.sorted { a, b in
            let aToday = today.contains(a.levelID.lowercased())
            let bToday = today.contains(b.levelID.lowercased())
            return aToday == bToday ? a.name < b.name : aToday
        }
    }

    private var savedSummary: String {
        let count = model.wishlist.count
        guard count > 0 else { return "Get pinged when it drops" }
        let hits = model.wishlistHits.count
        return "\(count == 1 ? "1 skin" : "\(count) skins") · \(hits == 0 ? "none" : "\(hits)") in store today"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ScreenTitle(kicker: query.isEmpty ? savedSummary : resultsSummary, title: "Wishlist")
                        .padding(.top, 12)
                    searchField
                        .padding(.top, 12)
                        .padding(.bottom, 8)
                    if query.isEmpty {
                        if !model.wishlistHits.isEmpty {
                            WishlistHitBanner(hits: model.wishlistHits)
                                .padding(.vertical, 8)
                                .develop()
                        }
                        if saved.isEmpty {
                            ContentUnavailableView("Nothing wishlisted yet", systemImage: "heart",
                                                   description: Text("Search for a skin above. When it shows up in your daily store or Night Market, you get a notification and the widget lights up."))
                                .padding(.top, 40)
                        }
                        ForEach(Array(saved.enumerated()), id: \.element.levelID) { index, skin in
                            row(skin).develop(delay: 0.06 + Double(min(index, 8)) * 0.07)
                        }
                    } else {
                        ForEach(results, id: \.levelID) { skin in row(skin) }
                        if results.isEmpty {
                            ContentUnavailableView.search(text: query).padding(.top, 40)
                        }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .background(PageBackground())
            .navigationDestination(for: SkinRoute.self) { SkinDetailView(route: $0) }
            .toolbarVisibility(.hidden, for: .navigationBar)
        }
        .onDisappear { removed = [] }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.textDim)
            TextField("Search all skins", text: $query, prompt: Text("Search all skins").foregroundStyle(Theme.textDim))
                .font(.system(size: 16))
                .foregroundStyle(Theme.text)
                .focused($searching)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
            if !query.isEmpty {
                Button {
                    query = ""
                    searching = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.textDim)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, query.isEmpty ? 16 : 2)
        .frame(height: 48)
        .background(Theme.surface, in: .capsule)
        .overlay(Capsule().strokeBorder(Theme.text.opacity(searching ? 0.6 : 0.28), lineWidth: 1))
        .contentShape(.capsule)
        .onTapGesture { searching = true }
    }

    private func row(_ skin: SkinInfo) -> some View {
        let id = skin.levelID.lowercased()
        let on = model.isWishlisted(id)
        let owned = model.isOwned(id)
        let tier = model.catalog?.tier(for: skin)
        let name = SkinName(skin.name)
        let inStore = model.wishlistHits.contains { $0.levelID.lowercased() == id }
        return HStack(spacing: 4) {
            NavigationLink(value: SkinRoute(levelID: skin.levelID, price: nil)) {
                HStack(spacing: 14) {
                    RemoteImage(url: skin.icon)
                        .frame(width: 100, height: 46)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(name.collection)
                            .font(Theme.serif(22))
                            .foregroundStyle(Theme.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        details(tier: tier, weapon: name.weapon, inStore: inStore, owned: owned)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.textDim)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
                .opacity(removed.contains(id) && !on ? 0.4 : owned && !on ? 0.72 : 1)
            }
            .buttonStyle(RowPressStyle())
            // A skin bought after it was wishlisted keeps its heart so it can still be removed.
            if owned && !on && !removed.contains(id) {
                OwnedBadge()
            } else {
                HeartButton(isOn: on) {
                    if on { removed.insert(id) } else { removed.remove(id) }
                    model.toggleWishlist(id)
                }
            }
        }
        .frame(height: 78)
        .hairlineBelow()
    }

    /// One text, so a long line shrinks evenly instead of piece by piece.
    private func details(tier: ContentTier?, weapon: String, inStore: Bool, owned: Bool) -> Text {
        var parts: [Text] = []
        if let tier { parts.append(Text(tier.name).foregroundStyle(Theme.tierText(tier.color))) }
        if !weapon.isEmpty { parts.append(Text(weapon)) }
        if inStore { parts.append(Text("in store today").foregroundStyle(Theme.text)) }
        if owned { parts.append(Text("owned").foregroundStyle(Theme.owned)) }
        guard let first = parts.first else { return Text(verbatim: "") }
        return parts.dropFirst().reduce(first) { Text("\($0) · \($1)") }
    }
}
