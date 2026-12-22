import SwiftUI
import UIKit
import ValorantCore
import WidgetKit

struct StoreWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StoreEntry

    var body: some View {
        Group {
            switch entry.state {
            case .signedOut:
                message("Open DailyStore to sign in", systemImage: "person.crop.circle.badge.exclamationmark")
            case let .failed(reason):
                message(reason, systemImage: "exclamationmark.triangle")
            case .ready:
                switch family {
                case .systemSmall: SmallStoreView(entry: entry)
                case .systemLarge: LargeStoreView(entry: entry)
                case .accessoryRectangular: RectangularStoreView(entry: entry)
                case .accessoryInline: InlineStoreView(entry: entry)
                case .accessoryCircular: CircularStoreView(entry: entry)
                default: MediumStoreView(entry: entry)
                }
            }
        }
        .widgetURL(URL(string: "dailystore://today"))
    }

    private func message(_ text: String, systemImage: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage).font(.title3)
            Text(text).font(.caption.weight(.semibold)).multilineTextAlignment(.center)
        }
        .foregroundStyle(Theme.text)
    }
}

struct WidgetBackdrop: View {
    var body: some View { Theme.ground }
}

private func tierText(_ item: WidgetItem) -> Color {
    item.colorHex.map(Theme.tierText) ?? Theme.textDim
}

private extension View {
    /// Surface tile with a hairline edge; a wishlisted skin's edge is solid ivory.
    func widgetTile(_ item: WidgetItem, radius: CGFloat) -> some View {
        background(Theme.surface, in: .rect(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius)
                .strokeBorder(item.wishlisted ? Theme.text : Theme.hairline, lineWidth: item.wishlisted ? 1.5 : 1))
    }
}

private struct SkinThumb: View {
    let item: WidgetItem

    var body: some View {
        if let data = item.image, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        } else {
            Image(systemName: "photo").foregroundStyle(Theme.textFaint)
        }
    }
}

private struct ResetLine: View {
    let entry: StoreEntry

    var body: some View {
        if entry.expired {
            Text("New store ready").font(.system(size: 11.5, weight: .semibold))
        } else {
            HStack(spacing: 3) {
                Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 9, weight: .semibold))
                Text(timerInterval: entry.date...max(entry.date, entry.resetsAt), countsDown: true)
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
            }
        }
    }
}

struct SmallStoreView: View {
    let entry: StoreEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Today").font(Theme.serif(20, italic: true))
                Spacer()
                if entry.wishlistCount > 0 { Image(systemName: "heart.fill").font(.caption2).foregroundStyle(Theme.heart) }
            }
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow { cell(0); cell(1) }
                GridRow { cell(2); cell(3) }
            }
            ResetLine(entry: entry).foregroundStyle(Theme.textDim)
        }
        .foregroundStyle(Theme.text)
    }

    @ViewBuilder private func cell(_ index: Int) -> some View {
        if entry.items.indices.contains(index) {
            let item = entry.items[index]
            SkinThumb(item: item)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(4)
                .widgetTile(item, radius: 10)
        } else {
            Color.clear
        }
    }
}

struct MediumStoreView: View {
    let entry: StoreEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Today’s \(Text("four").font(Theme.serif(22, italic: true)))").font(Theme.serif(22))
                Spacer()
                ResetLine(entry: entry).foregroundStyle(Theme.textDim)
            }
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow { tile(0); tile(1) }
                GridRow { tile(2); tile(3) }
            }
        }
        .foregroundStyle(Theme.text)
    }

    @ViewBuilder private func tile(_ index: Int) -> some View {
        if entry.items.indices.contains(index) {
            let item = entry.items[index]
            let name = SkinName(item.name)
            HStack(spacing: 6) {
                SkinThumb(item: item).frame(width: 56, height: 30)
                VStack(alignment: .leading, spacing: 0) {
                    Text(name.collection).font(Theme.serif(15)).lineLimit(1).minimumScaleFactor(0.7)
                    Text("\(item.price) VP").font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(tierText(item))
                }
                Spacer(minLength: 0)
            }
            .padding(6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .widgetTile(item, radius: 12)
        } else {
            Color.clear
        }
    }
}

struct LargeStoreView: View {
    let entry: StoreEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Today’s \(Text("four").font(Theme.serif(30, italic: true)))").font(Theme.serif(30))
                Spacer()
                if let vp = entry.vp {
                    Text("\(vp) VP").font(.system(size: 13, weight: .semibold).monospacedDigit()).foregroundStyle(Theme.textDim)
                }
            }
            ForEach(entry.items, id: \.levelID) { item in
                let name = SkinName(item.name)
                HStack(spacing: 12) {
                    SkinThumb(item: item).frame(width: 96, height: 42)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(name.collection).font(Theme.serif(20)).lineLimit(1).minimumScaleFactor(0.6)
                        if !name.weapon.isEmpty {
                            Text(name.weapon).font(.system(size: 11.5)).foregroundStyle(Theme.textDim)
                        }
                    }
                    Spacer(minLength: 0)
                    if item.wishlisted { Image(systemName: "heart.fill").font(.system(size: 13)).foregroundStyle(Theme.heart) }
                    Text("\(item.price) VP").font(.system(size: 13, weight: .semibold).monospacedDigit())
                        .foregroundStyle(tierText(item))
                }
                .padding(.horizontal, 10)
                .frame(maxHeight: .infinity)
                .widgetTile(item, radius: Theme.tileRadius)
            }
            HStack {
                ResetLine(entry: entry)
                Spacer()
                if let night = entry.nightMarketCount {
                    Label("Night Market · \(night)", systemImage: "moon")
                        .font(.system(size: 11.5, weight: .medium))
                }
            }
            .foregroundStyle(Theme.textDim)
        }
        .foregroundStyle(Theme.text)
    }
}

struct RectangularStoreView: View {
    let entry: StoreEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Image(systemName: entry.wishlistCount > 0 ? "heart.fill" : "sparkles")
                ResetLine(entry: entry)
            }
            .font(.system(size: 12, weight: .bold))
            ForEach(entry.items.prefix(3), id: \.levelID) { item in
                Text(item.name).font(.system(size: 12, weight: item.wishlisted ? .heavy : .medium)).lineLimit(1)
            }
        }
        .widgetAccentable()
    }
}

struct InlineStoreView: View {
    let entry: StoreEntry

    var body: some View {
        if entry.wishlistCount > 0 {
            Label("Wishlist skin in store", systemImage: "heart.fill")
        } else {
            Label {
                Text("Store resets \(entry.resetsAt, style: .relative)")
            } icon: {
                Image(systemName: "sparkles")
            }
        }
    }
}

struct CircularStoreView: View {
    let entry: StoreEntry

    var body: some View {
        let total = 86_400.0
        let left = max(0, entry.resetsAt.timeIntervalSince(entry.date))
        Gauge(value: total - min(left, total), in: 0...total) {
            Image(systemName: entry.wishlistCount > 0 ? "heart.fill" : "sparkles")
        } currentValueLabel: {
            Text("\(Int(left / 3600))h")
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
    }
}

#if DEBUG
/// Widget layouts rendered inside the app so CI screenshots can show them.
struct WidgetGallery: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                frame(SmallStoreView(entry: .placeholder()), width: 170, height: 170)
                frame(MediumStoreView(entry: .placeholder()), width: 364, height: 170)
                frame(LargeStoreView(entry: .placeholder()), width: 364, height: 382)
                frame(RectangularStoreView(entry: .placeholder()), width: 172, height: 76)
            }
            .padding()
        }
        .background(Color.black)
        .navigationTitle("Widget previews")
    }

    private func frame(_ view: some View, width: CGFloat, height: CGFloat) -> some View {
        view
            .padding(14)
            .frame(width: width, height: height)
            .background(WidgetBackdrop())
            .clipShape(.rect(cornerRadius: 22))
    }
}
#endif
