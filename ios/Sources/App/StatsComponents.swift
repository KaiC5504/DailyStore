import SwiftUI
import ValorantCore

/// Equal text tabs over a hairline for the agent, map and match pages, with the same sliding
/// underline as the Matches sections.
struct UnderlineTabs<T: Hashable>: View {
    let items: [(value: T, title: String)]
    @Binding var selection: T
    @Namespace private var underline

    init(_ items: [(value: T, title: String)], selection: Binding<T>) {
        self.items = items
        _selection = selection
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                Button { selection = item.value } label: {
                    TabLabel(title: item.title, on: item.value == selection, underline: underline)
                        .frame(maxWidth: .infinity)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.26), value: selection)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }
    }
}

struct TabLabel: View {
    let title: String
    let on: Bool
    let underline: Namespace.ID

    var body: some View {
        Text(title)
            .font(.system(size: 13.5, weight: .medium))
            .foregroundStyle(on ? Theme.text : Theme.textDim)
            .lineLimit(1)
            .frame(height: 44)
            .overlay(alignment: .bottom) {
                if on {
                    Rectangle().fill(Theme.text).frame(height: 1)
                        .matchedGeometryEffect(id: "underline", in: underline)
                }
            }
            .contentShape(.rect)
            .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A small eyebrow label over a serif number.
struct StatCell: View {
    let label: String
    let value: String
    var tint: Color = Theme.text
    var size: CGFloat = 26

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).smallEyebrow()
            Text(value)
                .font(Theme.serif(size))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }
}

/// A surface tile with one number, for rows of three or four.
struct StatTileSmall: View {
    let label: String
    let value: String
    var tint: Color = Theme.text

    var body: some View {
        StatCell(label: label, value: value, tint: tint, size: 28)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .galleryCard(radius: Theme.tileRadius)
    }
}

/// What every stats page shows when the scope has no games, or while the first digests are built.
struct EmptyScope: View {
    @Environment(MatchesModel.self) private var matches

    var body: some View {
        VStack(spacing: 6) {
            if matches.digestsReady {
                Text("No games")
                    .font(Theme.serif(32, italic: true))
                    .foregroundStyle(Theme.text)
                Text(matches.scopeLabel).eyebrow()
            } else {
                ProgressView().tint(Theme.textDim)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 200)
    }
}

/// Wins then losses in one bar; `scale` sets its length against the longest bar in the list.
struct WinLossBar: View {
    let wins: Int
    let losses: Int
    var scale: Double = 1
    var delay: Double = 0
    @State private var grown = false

    var body: some View {
        GeometryReader { proxy in
            let total = max(wins + losses, 1)
            let length = proxy.size.width * max(scale, 0.04)
            HStack(spacing: 2) {
                if wins > 0 {
                    Rectangle().fill(Theme.win).frame(width: length * CGFloat(wins) / CGFloat(total))
                }
                if losses > 0 {
                    Rectangle().fill(Theme.loss).frame(width: length * CGFloat(losses) / CGFloat(total))
                }
            }
            .scaleEffect(x: grown ? 1 : 0.02, anchor: .leading)
        }
        .frame(height: 2)
        .onAppear {
            withAnimation(.growIn.delay(0.25 + delay)) { grown = true }
        }
    }
}

/// Expands a list cut at its first rows.
struct SeeAllButton: View {
    let count: Int
    @Binding var expanded: Bool

    var body: some View {
        Button {
            withAnimation(.snappy) { expanded.toggle() }
        } label: {
            Text(expanded ? "Show less" : "See all \(count)")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

extension View {
    /// An equal share of a grid row, so the columns spread across the full width.
    func fillsColumn() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Tighter than `eyebrow`, for labels over numbers that sit three or four to a row.
    func smallEyebrow(_ color: Color = Theme.textDim) -> some View {
        font(.system(size: 10.5, weight: .semibold))
            .tracking(0.9)
            .textCase(.uppercase)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    /// A stretch of a stats page: full width on the ground, closed by a hairline.
    func statSection(padding: CGFloat = 20) -> some View {
        self.padding(.vertical, padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .hairlineBelow()
    }
}

extension Animation {
    /// Bars and rings growing from zero.
    static let growIn = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 0.9)
}

enum StatText {
    static func percent(_ value: Int?) -> String { value.map { "\($0)%" } ?? "–" }
    static func percent(_ value: Double?) -> String { value.map { String(format: "%.1f%%", $0) } ?? "–" }
    static func number(_ value: Int?) -> String { value.map(String.init) ?? "–" }
    static func signed(_ value: Int?) -> String { value.map { $0 > 0 ? "+\($0)" : "\($0)" } ?? "–" }
    static func kd(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(2))) }
    static func record(_ tally: Tally) -> String { "\(tally.won)/\(tally.played)" }
    static func wins(_ wins: Int, _ games: Int) -> String { "\(wins)W \(games - wins)L" }

    static func playtime(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds) / 60
        return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
    }
}

struct SectionLabel: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(Theme.serif(21, italic: true))
            .foregroundStyle(Theme.text)
    }
}

extension MatchOutcome {
    var label: String {
        switch self {
        case .win: "Victory"
        case .loss: "Defeat"
        case .draw: "Draw"
        case let .placement(place): Self.ordinal(place)
        }
    }

    var color: Color {
        switch self {
        case .win: Theme.win
        case .loss: Theme.loss
        case .draw: Theme.textDim
        case let .placement(place): place == 1 ? Theme.win : place <= 3 ? Theme.text : Theme.textDim
        }
    }

    static func ordinal(_ n: Int) -> String {
        let suffix = (11...13).contains(n % 100) ? "th" : ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][n % 10]
        return "\(n)\(suffix)"
    }
}

extension MatchAssets.AgentInfo {
    var tint: Color { colors.first.map { Color(rgbaHex: $0) } ?? Theme.fallbackTier }
}
