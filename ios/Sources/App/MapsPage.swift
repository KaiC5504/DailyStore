import SwiftUI
import ValorantCore

struct MapsPage: View {
    @Environment(MatchesModel.self) private var matches

    var body: some View {
        let career = matches.career
        VStack(spacing: 20) {
            if career.games == 0 {
                EmptyScope()
            } else {
                SideSplit(attack: career.attack, defense: career.defense).develop()
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(Array(career.maps.enumerated()), id: \.element.id) { index, line in
                        NavigationLink(value: MapRoute(url: line.key)) {
                            MapTile(line: line, index: index)
                        }
                        .buttonStyle(PressableStyle())
                    }
                    if !notPlayed(career).isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Not played").smallEyebrow()
                            Text(notPlayed(career).joined(separator: " · "))
                                .font(Theme.serif(19))
                                .foregroundStyle(Theme.textDim)
                                .lineLimit(3)
                                .minimumScaleFactor(0.8)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, minHeight: 128, maxHeight: .infinity, alignment: .topLeading)
                        .galleryCard()
                    }
                }
            }
        }
    }

    /// Riot doesn't publish the map pool, so this is every map you have played Competitive on but not in this scope.
    private func notPlayed(_ career: CareerStats) -> [String] {
        let played = Set(career.maps.map(\.key))
        let pool = Set(matches.digests.filter { $0.queue == "competitive" && !$0.isCustom }.map(\.mapURL))
        return pool.subtracting(played).compactMap { matches.assets?.map($0)?.name }.sorted()
    }
}

/// Attack rounds won to the left, defense to the right, from a shared centre.
struct SideSplit: View {
    let attack: Tally
    let defense: Tally
    @State private var grown = false

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .lastTextBaseline) {
                StatCell(label: "Attack", value: StatText.percent(attack.rate), size: 46)
                Spacer()
                Text("Rounds won")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.textDim)
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("Defense").smallEyebrow()
                    Text(StatText.percent(defense.rate)).font(Theme.serif(46)).foregroundStyle(Theme.text)
                }
            }
            GeometryReader { proxy in
                let half = proxy.size.width / 2 - 2
                HStack(spacing: 4) {
                    ZStack(alignment: .trailing) {
                        Rectangle().fill(Theme.hairlineStrong)
                        Rectangle().fill(Theme.attack)
                            .frame(width: half * CGFloat(attack.rate ?? 0) / 100)
                            .scaleEffect(x: grown ? 1 : 0.02, anchor: .trailing)
                    }
                    ZStack(alignment: .leading) {
                        Rectangle().fill(Theme.hairlineStrong)
                        Rectangle().fill(Theme.defense)
                            .frame(width: half * CGFloat(defense.rate ?? 0) / 100)
                            .scaleEffect(x: grown ? 1 : 0.02, anchor: .leading)
                    }
                }
            }
            .frame(height: 3)
        }
        .statSection()
        .onAppear {
            withAnimation(.growIn.delay(0.25)) { grown = true }
        }
    }
}

private struct MapTile: View {
    @Environment(MatchesModel.self) private var matches
    let line: CareerStats.Line
    let index: Int

    var body: some View {
        let map = matches.assets?.map(line.key)
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(map?.name ?? "Map")
                    .font(Theme.serif(26))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 4)
                Text("\(line.winRate)%")
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundStyle(line.winRate >= 50 ? Theme.win : Theme.loss)
            }
            Text(StatText.wins(line.wins, line.games))
                .font(.system(size: 12.5).monospacedDigit())
                .foregroundStyle(Theme.text.opacity(0.8))
            Spacer(minLength: 10)
            VStack(spacing: 5) {
                sideBar(Theme.attack, line.attack.rate)
                sideBar(Theme.defense, line.defense.rate)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, minHeight: 128, alignment: .topLeading)
        .background {
            ZStack {
                FillImage(url: map?.banner)
                LinearGradient(colors: [Theme.ground.opacity(0.5), Theme.ground.opacity(0.88)], startPoint: .top, endPoint: .bottom)
            }
        }
        .clipShape(.rect(cornerRadius: Theme.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Theme.hairline, lineWidth: 1))
        .develop(delay: 0.08 + Double(min(index, 8)) * 0.07)
    }

    private func sideBar(_ color: Color, _ rate: Int?) -> some View {
        HStack(spacing: 6) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Rectangle().fill(Theme.hairlineStrong)
                    Rectangle().fill(color).frame(width: proxy.size.width * CGFloat(rate ?? 0) / 100)
                }
            }
            .frame(height: 2)
            Text(StatText.percent(rate))
                .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                .foregroundStyle(Theme.text.opacity(0.8))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: 34, alignment: .trailing)
        }
    }
}
