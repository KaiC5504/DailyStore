import SwiftUI
import ValorantCore

struct RoundsPage: View {
    @Environment(MatchesModel.self) private var matches

    var body: some View {
        let career = matches.career
        VStack(spacing: 0) {
            if career.games == 0 {
                EmptyScope()
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel("Round win rate")
                    HStack(alignment: .top, spacing: 20) {
                        impact(career.withFirstKill, "You get first kill", Theme.win)
                        impact(career.withFirstDeath, "You die first", Theme.loss)
                    }
                }
                .statSection()
                .develop()
                BuyColumns(buys: [("Pistol", career.pistol), ("Eco", career.eco), ("Force", career.force), ("Full", career.full)])
                    .develop(delay: 0.08)
                ClutchDots(clutches: career.clutches, total: career.clutch)
                    .develop(delay: 0.16)
                HStack(spacing: 8) {
                    StatTileSmall(label: "Plants", value: "\(career.plants)")
                    StatTileSmall(label: "Defuses", value: "\(career.defuses)")
                    StatTileSmall(label: "Flawless", value: "\(career.flawless)")
                }
                .padding(.top, 20)
                .develop(delay: 0.24)
            }
        }
    }

    private func impact(_ tally: Tally, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(StatText.percent(tally.rate))
                .font(Theme.serif(52))
                .foregroundStyle(color)
            GrowBar(fraction: Double(tally.rate ?? 0) / 100, color: color)
            HStack {
                Text(label)
                Spacer(minLength: 4)
                Text(StatText.record(tally)).monospacedDigit()
            }
            .font(.system(size: 12.5))
            .foregroundStyle(Theme.textDim)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Round win % for each kind of buy as columns that grow in.
private struct BuyColumns: View {
    let buys: [(name: String, tally: Tally)]
    @State private var grown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("Win rate by buy")
            HStack(alignment: .bottom, spacing: 14) {
                ForEach(buys.indices, id: \.self) { index in
                    let buy = buys[index]
                    let rate = buy.tally.rate ?? 0
                    VStack(spacing: 6) {
                        Text(StatText.percent(buy.tally.rate))
                            .font(Theme.serif(26))
                            .foregroundStyle(Theme.text)
                        Rectangle()
                            .fill(Theme.surface)
                            .overlay(alignment: .bottom) {
                                Rectangle()
                                    .fill(Theme.text.opacity(rate >= 50 ? 1 : 0.4))
                                    .frame(height: max(CGFloat(rate), 2))
                                    .scaleEffect(y: grown ? 1 : 0.02, anchor: .bottom)
                            }
                            .frame(width: 20, height: 100)
                            .animation(.growIn.delay(0.25 + Double(index) * 0.06), value: grown)
                        Text(buy.name).smallEyebrow()
                        Text(StatText.record(buy.tally)).font(.system(size: 12).monospacedDigit())
                            .foregroundStyle(Theme.textDim)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .statSection()
        .onAppear { grown = true }
    }
}

/// One row per clutch size, a dot per attempt: teal when won.
private struct ClutchDots: View {
    let clutches: [Tally]
    let total: Tally

    private static let maxDots = 12

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionLabel("Clutches")
                Spacer()
                Text(StatText.record(total)).font(Theme.serif(26)).foregroundStyle(Theme.text)
            }
            ForEach(clutches.indices, id: \.self) { index in
                let tally = clutches[index]
                HStack(spacing: 10) {
                    Text("1v\(index + 1)")
                        .font(.system(size: 14, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.text)
                        .frame(width: 32, alignment: .leading)
                    HStack(spacing: 4) {
                        ForEach(0..<min(tally.played, Self.maxDots), id: \.self) { dot in
                            Circle()
                                .fill(dot < tally.won ? Theme.win : Theme.hairlineStrong)
                                .frame(width: 9, height: 9)
                        }
                        if tally.played > Self.maxDots {
                            Text("+\(tally.played - Self.maxDots)").font(.system(size: 11)).foregroundStyle(Theme.textDim)
                        }
                    }
                    Spacer(minLength: 4)
                    Text(StatText.record(tally))
                        .font(.system(size: 14, weight: .semibold).monospacedDigit())
                        .foregroundStyle(tally.played > 0 ? Theme.text : Theme.textFaint)
                }
            }
        }
        .statSection()
    }
}
