import SwiftUI
import ValorantCore

struct SkinDetailView: View {
    @Environment(AppModel.self) private var model
    let route: SkinRoute
    /// Zoom transitions pass a longer delay so the page develops after the zoom settles
    /// instead of both animating the same layers at once, which dropped frames.
    var entranceDelay = 0.1

    @State private var chroma: SkinChroma?
    @State private var level: SkinLevel?
    @State private var tilt: CGSize = .zero
    @State private var appeared = false
    @State private var videoReady = false
    @AppStorage("previewSound") private var sound = true

    private var skin: SkinInfo? { model.catalog?.skin(route.levelID) }
    private var tier: ContentTier? { skin.flatMap { model.catalog?.tier(for: $0) } }
    private var color: Color { model.catalog.tierColor(route.levelID) }

    private var video: URL? { level?.video ?? chroma?.video }
    private var art: URL? { chroma?.render ?? skin?.icon }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero
                titleBlock
                priceRows
                    .padding(.top, 18)
                    .develop(delay: entranceDelay + 0.08)
                wishlistButton
                    .padding(.top, 20)
                    .develop(delay: entranceDelay + 0.16)
                if let skin, skin.chromas.count > 1 {
                    chromaPicker(skin)
                        .padding(.top, 30)
                        .develop(delay: entranceDelay + 0.24)
                }
                if let skin, skin.levels.contains(where: { $0.video != nil }) {
                    levelPicker(skin)
                        .padding(.top, 26)
                        .develop(delay: entranceDelay + 0.32)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 48)
        }
        .scrollIndicators(.hidden)
        .background(PageBackground())
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.56).delay(entranceDelay)) { appeared = true }
        }
        .task(id: skin?.name) {
            guard let skin else { return }
            let videos = skin.levels.compactMap(\.video) + skin.chromas.compactMap(\.video)
            await VideoCache.shared.prefetch(videos)
        }
    }

    private var hero: some View {
        ZStack {
            if let video {
                ZStack {
                    if !videoReady {
                        RemoteImage(url: art)
                            .padding(20)
                            .opacity(0.3)
                        ProgressView().tint(Theme.text).controlSize(.large)
                    }
                    LoopingVideo(url: video, muted: !sound, ready: $videoReady)
                        .opacity(videoReady ? 1 : 0)
                }
                .clipShape(.rect(cornerRadius: Theme.cardRadius))
                .animation(.smooth(duration: 0.25), value: videoReady)
                .transition(.opacity)
            } else {
                RemoteImage(url: art)
                    .padding(20)
                    .shadow(color: .black.opacity(0.55), radius: 18, y: 16)
                    .scaleEffect(appeared ? 1 : 0.94)
                    .id(art)
                    .transition(.asymmetric(insertion: .scale(scale: 0.8).combined(with: .opacity), removal: .opacity))
            }
        }
        .frame(height: 280)
        .frame(maxWidth: .infinity)
        .rotation3DEffect(.degrees(Double(tilt.width) / 9), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
        .rotation3DEffect(.degrees(Double(-tilt.height) / 12), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
        .gesture(
            DragGesture()
                .onChanged { tilt = $0.translation }
                .onEnded { _ in withAnimation(.spring(response: 0.5, dampingFraction: 0.5)) { tilt = .zero } }
        )
        .animation(.smooth, value: video)
        .onChange(of: video) { videoReady = false }
        .animation(.smooth, value: art)
        // Behind the tilt, and wider than the art so the glow fades out before it meets an edge.
        .background {
            RadialGradient(colors: [color.opacity(0.3), .clear], center: .center, startRadius: 0, endRadius: 200)
                .frame(width: 400, height: 400)
                .opacity(appeared ? 1 : 0)
        }
        // Outside the tilt so the drag gesture and 3D transform can't take the tap.
        .overlay(alignment: .bottomTrailing) {
            if video != nil { soundButton.transition(.opacity) }
        }
        .padding(.top, 8)
    }

    private var soundButton: some View {
        Button {
            sound.toggle()
        } label: {
            Image(systemName: sound ? "speaker.wave.2.fill" : "speaker.slash.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.text)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 44, height: 44)
                .background(Theme.surface, in: .circle)
                .overlay(Circle().strokeBorder(Theme.hairlineStrong, lineWidth: 1))
        }
        .accessibilityLabel(sound ? "Mute preview" : "Unmute preview")
        .buttonStyle(.plain)
        .padding(10)
        .sensoryFeedback(.selection, trigger: sound)
    }

    private var titleBlock: some View {
        let name = SkinName(skin?.name ?? "New skin")
        return VStack(alignment: .leading, spacing: 4) {
            TierBadge(tier: tier)
            Text(name.collection)
                .font(Theme.serif(46))
                .lineHeight(.multiple(factor: 1))
                .foregroundStyle(Theme.text)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            if skin != nil, !name.weapon.isEmpty {
                Text(name.weapon)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textDim)
                    .padding(.top, 8)
            }
            if skin == nil, model.catalog != nil {
                Label("Details coming soon", systemImage: "sparkles")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.newItem)
            }
        }
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 8)
    }

    @ViewBuilder private var priceRows: some View {
        if let price = route.price {
            VStack(spacing: 0) {
                Rectangle().fill(Theme.hairline).frame(height: 1)
                detailRow("Price") { VPPrice(amount: price, size: 17, original: route.original) }
                if let vp = model.snapshot?.wallet.vp, !model.isOwned(route.levelID) {
                    detailRow(vp >= price ? "Wallet after" : "Short by") {
                        VPPrice(amount: abs(vp - price), size: 14)
                    }
                }
            }
        }
    }

    private func detailRow(_ label: String, @ViewBuilder value: () -> some View) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 14))
                .foregroundStyle(Theme.textDim)
            Spacer()
            value()
        }
        .frame(height: 50)
        .hairlineBelow()
    }

    private func chromaPicker(_ skin: SkinInfo) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("Variants")
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(skin.chromas, id: \.id) { item in
                        let selected = (chroma ?? skin.chromas.first) == item
                        Button {
                            withAnimation(.snappy) {
                                chroma = item
                                level = nil
                            }
                        } label: {
                            VStack(spacing: 8) {
                                RemoteImage(url: item.swatch ?? item.render, contentMode: .fill)
                                    .frame(width: 46, height: 46)
                                    .clipShape(.circle)
                                    .padding(4)
                                    .overlay(Circle().strokeBorder(selected ? Theme.text : Theme.hairline, lineWidth: selected ? 1.5 : 1))
                                Text(item.name)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .foregroundStyle(selected ? Theme.text : Theme.textDim)
                            }
                            .frame(width: 84)
                            .contentShape(.rect)
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, Theme.gutter)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -Theme.gutter)
        }
    }

    private func levelPicker(_ skin: SkinInfo) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionLabel("Upgrades")
            ForEach(skin.levels, id: \.id) { item in
                let selected = level == item
                Button {
                    withAnimation(.snappy) { level = selected ? nil : item }
                } label: {
                    HStack(spacing: 10) {
                        Text(item.name)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.text)
                        if let upgrade = item.upgrade {
                            Text(upgrade)
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.textDim)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        if item.video != nil {
                            Image(systemName: selected ? "stop.fill" : "play.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(selected ? Theme.ground : Theme.text)
                                .contentTransition(.symbolEffect(.replace))
                                .frame(width: 32, height: 32)
                                .background(selected ? Theme.text : .clear, in: .circle)
                                .overlay(Circle().strokeBorder(Theme.hairlineStrong, lineWidth: 1))
                        }
                    }
                    .frame(height: 54)
                    .contentShape(.rect)
                    .hairlineBelow()
                }
                .buttonStyle(RowPressStyle())
                .disabled(item.video == nil)
            }
        }
    }

    @ViewBuilder private var wishlistButton: some View {
        let on = model.isWishlisted(route.levelID)
        if model.isOwned(route.levelID) && !on {
            Label("In your collection", systemImage: "checkmark.seal.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.owned)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Theme.surface, in: .capsule)
        } else {
            wishlistToggle(on)
        }
    }

    private func wishlistToggle(_ on: Bool) -> some View {
        Button {
            withAnimation(.easeOut(duration: 0.2)) { model.toggleWishlist(route.levelID) }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: on ? "heart.fill" : "heart")
                    .foregroundStyle(on ? Theme.heart : Theme.ground)
                    .contentTransition(.symbolEffect(.replace))
                Text(on ? "On your wishlist" : "Add to wishlist")
                    .foregroundStyle(on ? Theme.text : Theme.ground)
            }
            .font(.system(size: 15, weight: .semibold))
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(on ? Theme.surface : Theme.text, in: .capsule)
            .overlay(Capsule().strokeBorder(on ? Theme.hairlineStrong : .clear, lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
        .sensoryFeedback(.success, trigger: on)
    }
}
