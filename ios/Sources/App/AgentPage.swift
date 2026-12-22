import SwiftUI
import ValorantCore

/// One agent within the current scope: stats, maps played on it, guns used on it.
struct AgentPage: View {
    @Environment(MatchesModel.self) private var matches
    let id: String
    @State private var tab = Tab.stats

    enum Tab: String, CaseIterable {
        case stats = "Stats", maps = "Maps", guns = "Guns"
    }

    var body: some View {
        let career = matches.career { $0.agent == id }
        let agent = matches.assets?.agent(id)
        ScrollView {
            VStack(spacing: 0) {
                hero(career, agent).develop()
                if career.games == 0 {
                    EmptyScope()
                } else {
                    UnderlineTabs(Tab.allCases.map { ($0, $0.rawValue) }, selection: $tab)
                        .padding(.top, 10)
                    switch tab {
                    case .stats: stats(career)
                    case .maps: maps(career)
                    case .guns: KillBars(lines: career.guns).padding(.top, 20)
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

    private func hero(_ career: CareerStats, _ agent: MatchAssets.AgentInfo?) -> some View {
        HStack(alignment: .bottom, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(agent?.role ?? "Agent") · \(career.games == 1 ? "1 game" : "\(career.games) games")").eyebrow()
                Text(agent?.name ?? "Agent")
                    .font(Theme.serif(54))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                HStack(spacing: 6) {
                    Text("\(career.wins)W").foregroundStyle(Theme.win)
                    Text("\(career.losses)L").foregroundStyle(Theme.loss)
                    Text("· \(StatText.percent(career.winRate))").foregroundStyle(Theme.textDim)
                }
                .font(.system(size: 15, weight: .medium).monospacedDigit())
            }
            .padding(20)
            Spacer(minLength: 0)
            FillImage(url: agent?.portrait ?? agent?.icon, alignment: .top)
                .frame(width: 150, height: 180)
                .mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))
        }
        .frame(maxWidth: .infinity)
        .background {
            RadialGradient(colors: [(agent?.tint ?? Theme.fallbackTier).opacity(0.32), .clear], center: .bottomTrailing,
                           startRadius: 0, endRadius: 280)
        }
        .galleryCard(radius: Theme.heroRadius)
        .clipShape(.rect(cornerRadius: Theme.heroRadius))
    }

    private func stats(_ career: CareerStats) -> some View {
        VStack(spacing: 20) {
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 16) {
                GridRow {
                    StatCell(label: "K/D", value: StatText.kd(career.kd), size: 36).fillsColumn()
                    StatCell(label: "Avg PS", value: StatText.number(career.performance), size: 36).fillsColumn()
                    StatCell(label: "HS%", value: StatText.percent(career.shots.percent(\.head)), size: 36).fillsColumn()
                }
                GridRow {
                    StatCell(label: "ADR", value: StatText.number(career.adr), size: 36).fillsColumn()
                    StatCell(label: "KAST", value: StatText.percent(career.kast), size: 36).fillsColumn()
                    StatCell(label: "FK · FD", value: "\(career.firstKills) · \(career.firstDeaths)", size: 36).fillsColumn()
                }
            }
            .statSection()
            HStack(spacing: 8) {
                StatTileSmall(label: "3K", value: "\(career.multiKills[1])")
                StatTileSmall(label: "4K", value: "\(career.multiKills[2])")
                StatTileSmall(label: "Ace", value: "\(career.multiKills[3])", tint: Theme.gold)
                StatTileSmall(label: "Clutch", value: StatText.record(career.clutch))
            }
        }
    }

    private func maps(_ career: CareerStats) -> some View {
        VStack(spacing: 0) {
            ForEach(career.maps) { line in
                NavigationLink(value: MapRoute(url: line.key)) {
                    LineRow(title: matches.assets?.map(line.key)?.name ?? "Map", image: matches.assets?.map(line.key)?.banner,
                            wide: true, line: line)
                }
                .buttonStyle(RowPressStyle())
            }
        }
    }
}

/// A map or agent with its record, win % and K/D, for the small lists on the agent and map pages.
struct LineRow: View {
    let title: String
    let image: URL?
    var wide = false
    let line: CareerStats.Line

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if wide {
                    FillImage(url: image)
                        .frame(width: 78, height: 44)
                        .clipShape(.rect(cornerRadius: 10))
                } else {
                    RemoteImage(url: image)
                        .frame(width: 42, height: 42)
                        .background(Theme.surface)
                        .clipShape(.circle)
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(Theme.serif(21))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                Text("\(line.games == 1 ? "1 game" : "\(line.games) games") · \(StatText.wins(line.wins, line.games))")
                    .font(.system(size: 12.5).monospacedDigit())
                    .foregroundStyle(Theme.textDim)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Text("\(line.winRate)%")
                .foregroundStyle(line.winRate >= 50 ? Theme.win : Theme.loss)
                .frame(width: 46, alignment: .trailing)
            Text(StatText.kd(line.kd))
                .foregroundStyle(Theme.text)
                .frame(width: 40, alignment: .trailing)
        }
        .font(.system(size: 14, weight: .semibold).monospacedDigit())
        .frame(height: 68)
        .contentShape(.rect)
        .hairlineBelow()
    }
}
