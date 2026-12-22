import SwiftUI
import ValorantCore

/// One map within the current scope: sides, sites and the agents played on it.
struct MapPage: View {
    @Environment(MatchesModel.self) private var matches
    let url: String
    @State private var tab = Tab.rounds

    enum Tab: String, CaseIterable {
        case rounds = "Rounds", sites = "Sites", agents = "Agents"
    }

    var body: some View {
        let career = matches.career { $0.mapURL == url }
        ScrollView {
            VStack(spacing: 0) {
                hero(career).develop()
                if career.games == 0 {
                    EmptyScope()
                } else {
                    UnderlineTabs(Tab.allCases.map { ($0, $0.rawValue) }, selection: $tab)
                        .padding(.top, 10)
                    switch tab {
                    case .rounds: rounds(career)
                    case .sites: sites(career)
                    case .agents: agents(career)
                    }
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 110)
            .animation(.smooth, value: tab)
        }
        #if DEBUG
        .task { if let start = UserDefaults.standard.string(forKey: "DemoPageTab").flatMap(Tab.init) { tab = start } }
        #endif
        .scrollIndicators(.hidden)
        .background(PageBackground())
    }

    private func hero(_ career: CareerStats) -> some View {
        let map = matches.assets?.map(url)
        return VStack(alignment: .leading, spacing: 4) {
            Spacer(minLength: 0)
            Text(career.games == 1 ? "1 game" : "\(career.games) games").eyebrow(Theme.text.opacity(0.8))
            Text(map?.name ?? "Map")
                .font(Theme.serif(58))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            HStack(spacing: 6) {
                Text("\(career.wins)W").foregroundStyle(Theme.win)
                Text("\(career.losses)L").foregroundStyle(Theme.loss)
                Text("· \(StatText.percent(career.winRate))").foregroundStyle(Theme.text.opacity(0.8))
            }
            .font(.system(size: 15, weight: .medium).monospacedDigit())
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 190, alignment: .bottomLeading)
        .background {
            ZStack {
                FillImage(url: map?.splash)
                LinearGradient(colors: [Theme.ground.opacity(0.2), Theme.ground.opacity(0.92)], startPoint: .top, endPoint: .bottom)
            }
        }
        .clipShape(.rect(cornerRadius: Theme.heroRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.heroRadius).strokeBorder(Theme.hairline, lineWidth: 1))
    }

    private func rounds(_ career: CareerStats) -> some View {
        VStack(spacing: 20) {
            HStack(spacing: 20) {
                side("Attack", career.attack, Theme.attack)
                side("Defense", career.defense, Theme.defense)
            }
            .statSection()
            HStack(spacing: 8) {
                StatTileSmall(label: "Pistols", value: StatText.record(career.pistol))
                StatTileSmall(label: "Start atk", value: StatText.wins(career.startAttack.won, career.startAttack.played))
                StatTileSmall(label: "Start def", value: StatText.wins(career.startDefense.won, career.startDefense.played))
            }
        }
    }

    private func side(_ name: String, _ tally: Tally, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            StatCell(label: name, value: StatText.percent(tally.rate), size: 52)
            GrowBar(fraction: Double(tally.rate ?? 0) / 100, color: color)
            Text("\(tally.won) of \(tally.played)")
                .font(.system(size: 12.5).monospacedDigit())
                .foregroundStyle(Theme.textDim)
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sites(_ career: CareerStats) -> some View {
        let letters = career.sites.keys.sorted()
        return VStack(spacing: 0) {
            siteList("Attack · after plant", letters.map { ($0, career.sites[$0]!.postPlant) }, unit: "plant", color: Theme.attack)
            siteList("Defense · retakes", letters.map { ($0, career.sites[$0]!.retake) }, unit: "retake", color: Theme.defense)
        }
    }

    private func siteList(_ title: String, _ rows: [(site: String, tally: Tally)], unit: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionLabel(title)
                .padding(.top, 22)
                .padding(.bottom, 2)
            let played = rows.filter { $0.tally.played > 0 }
            if played.isEmpty {
                Text("–").font(Theme.serif(26)).foregroundStyle(Theme.textFaint)
            }
            ForEach(played, id: \.site) { row in
                HStack(spacing: 14) {
                    Text(row.site)
                        .font(Theme.serif(32))
                        .foregroundStyle(color)
                        .frame(width: 28, alignment: .leading)
                    Text(row.tally.played == 1 ? "1 \(unit)" : "\(row.tally.played) \(unit)s")
                        .font(.system(size: 14).monospacedDigit())
                        .foregroundStyle(Theme.textDim)
                    Spacer()
                    Text(StatText.percent(row.tally.rate))
                        .font(.system(size: 16, weight: .semibold).monospacedDigit())
                        .foregroundStyle((row.tally.rate ?? 0) >= 50 ? Theme.win : Theme.loss)
                }
                .frame(height: 58)
                .hairlineBelow()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func agents(_ career: CareerStats) -> some View {
        VStack(spacing: 0) {
            ForEach(career.agents) { line in
                NavigationLink(value: AgentRoute(id: line.key)) {
                    LineRow(title: matches.assets?.agent(line.key)?.name ?? "Agent", image: matches.assets?.agent(line.key)?.icon,
                            line: line)
                }
                .buttonStyle(RowPressStyle())
            }
        }
    }
}
