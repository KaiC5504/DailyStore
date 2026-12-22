import SwiftUI
import ValorantCore

struct NightMarketView: View {
    @Environment(AppModel.self) private var model
    @Namespace private var zoom
    var close: () -> Void = {}

    var body: some View {
        NavigationStack {
            FitPage(minHeight: 700, refresh: { await model.refresh(force: true) }) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top) {
                        ScreenTitle(kicker: "Limited discounts", title: "Night Market")
                        Button(action: close) {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.text)
                                .frame(width: 44, height: 44)
                                .overlay(Circle().strokeBorder(Theme.hairlineStrong, lineWidth: 1))
                                .contentShape(.circle)
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityLabel("Close")
                    }
                    .padding(.top, 8)
                    if let snapshot = model.snapshot, let offers = snapshot.storefront.nightMarket {
                        statusLine(offers, ends: snapshot.nightMarketEndsAt)
                            .padding(.top, 4)
                        FillGrid(items: offers) { index, offer in
                            NightCard(offer: offer, zoom: zoom)
                                .develop(delay: 0.06 + Double(index) * 0.07)
                        }
                        .frame(maxHeight: .infinity)
                        .padding(.top, 10)
                    } else {
                        ContentUnavailableView("No Night Market right now", systemImage: "moon.zzz",
                                               description: Text("It shows up here the moment Riot opens one."))
                            .frame(maxHeight: .infinity)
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
    }

    private func statusLine(_ offers: [NightMarketOffer], ends: Date?) -> some View {
        HStack(spacing: 6) {
            if let ends {
                Text("Ends in")
                if ends.timeIntervalSinceNow > 86_400 {
                    Text(ends, style: .relative)
                        .font(.system(size: 14, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.text)
                } else {
                    RollingCountdown(end: ends)
                }
            }
            Spacer(minLength: 8)
            if offers.contains(where: { !model.isRevealed($0) }) {
                Button {
                    for (index, offer) in offers.enumerated() {
                        withAnimation(NightCard.flip.delay(Double(index) * 0.12)) { model.reveal(offer) }
                    }
                } label: {
                    Text("Reveal all")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .padding(.horizontal, 16)
                        .frame(height: 36)
                        .overlay(Capsule().strokeBorder(Theme.hairlineStrong, lineWidth: 1))
                        .frame(height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(PressableStyle())
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(Theme.textDim)
        .frame(height: 44)
    }
}

private struct NightCard: View {
    @Environment(AppModel.self) private var model
    let offer: NightMarketOffer
    let zoom: Namespace.ID

    static let flip = Animation.spring(response: 0.6, dampingFraction: 0.7)

    private var skinID: String { offer.offer.itemID }
    private var revealed: Bool { model.isRevealed(offer) }

    var body: some View {
        ZStack {
            front
                .opacity(revealed ? 1 : 0)
                .rotation3DEffect(.degrees(revealed ? 0 : -180), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
            back
                .opacity(revealed ? 0 : 1)
                .rotation3DEffect(.degrees(revealed ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { flipGlow }
        .sensoryFeedback(.impact(weight: .medium), trigger: revealed)
    }

    /// The tier colour flares behind the card while it turns, then goes.
    private var flipGlow: some View {
        RoundedRectangle(cornerRadius: Theme.cardRadius)
            .fill(model.catalog.tierColor(skinID))
            .blur(radius: 18)
            .keyframeAnimator(initialValue: 0.0, trigger: revealed) { view, glow in
                view.opacity(glow)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(0.7, duration: 0.2)
                    CubicKeyframe(0, duration: 0.8)
                }
            }
            .allowsHitTesting(false)
    }

    private var back: some View {
        Button {
            withAnimation(Self.flip) { model.reveal(offer) }
        } label: {
            VStack(spacing: 8) {
                Text("?")
                    .font(Theme.serif(64, italic: true))
                    .foregroundStyle(Theme.text)
                Text("Tap to reveal").eyebrow()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.cardRadius - 8)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
                    .padding(8)
            }
            .galleryCard()
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .allowsHitTesting(!revealed)
        .accessibilityHidden(revealed)
    }

    private var front: some View {
        let skin = model.catalog?.skin(skinID)
        let name = SkinName(skin?.name ?? (model.catalog == nil ? "Loading…" : "New skin"))
        return ZStack(alignment: .topTrailing) {
            NavigationLink(value: SkinRoute(levelID: skinID, price: offer.discountedCost, original: offer.offer.cost)) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("−\(offer.discountPercent)%")
                        .font(Theme.serif(28))
                        .foregroundStyle(Theme.win)
                    RemoteImage(url: skin?.icon)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .shadow(color: .black.opacity(0.5), radius: 10, y: 8)
                    Text(name.collection)
                        .font(Theme.serif(22))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    if skin != nil, !name.weapon.isEmpty {
                        Text(name.weapon)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.textDim)
                    }
                    VPPrice(amount: offer.discountedCost, size: 15, original: offer.offer.cost)
                        .padding(.top, 7)
                }
                .padding(.horizontal, 14)
                .padding(.top, 9)
                .padding(.bottom, 13)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .galleryCard()
                .matchedTransitionSource(id: skinID, in: zoom)
            }
            .buttonStyle(PressableStyle())
            HeartButton(isOn: model.isWishlisted(skinID), size: 17) { model.toggleWishlist(skinID) }
                .padding(.top, 4)
                .padding(.trailing, 4)
        }
        .allowsHitTesting(revealed)
        .accessibilityHidden(!revealed)
    }
}
