import SwiftUI
import ValorantCore

struct AgentsPage: View {
    @Environment(MatchesModel.self) private var matches
    @State private var sort = Sort.games
    @State private var showAll = false

    enum Sort: String, CaseIterable {
        case games = "Games", winRate = "Win %", kd = "K/D"
    }

    private static let shortList = 8

    var body: some View {
        let career = matches.career
        VStack(spacing: 0) {
            if career.games == 0 {
                EmptyScope()
            } else {
                RoleSplit(lines: career.agents).develop()
                if let main = career.agents.first {
                    NavigationLink(value: AgentRoute(id: main.key)) {
                        MainAgentCard(line: main)
                    }
                    .buttonStyle(PressableStyle())
                    .padding(.top, 20)
                    .develop(delay: 0.08)
                }
                list(career.agents).develop(delay: 0.16)
            }
        }
    }

    private func sorted(_ lines: [CareerStats.Line]) -> [CareerStats.Line] {
        switch sort {
        case .games: lines
        case .winRate: lines.sorted { ($0.winRate, $0.games) > ($1.winRate, $1.games) }
        case .kd: lines.sorted { ($0.kd, $0.games) > ($1.kd, $1.games) }
        }
    }

    private func list(_ lines: [CareerStats.Line]) -> some View {
        let rows = sorted(lines)
        let most = lines.map(\.games).max() ?? 1
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                SectionLabel("All agents")
                Spacer()
                Menu {
                    Picker("Sort", selection: $sort) {
                        ForEach(Sort.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(sort.rawValue)
                        Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
                    }
                    .eyebrow()
                    .frame(height: 44)
                    .contentShape(.rect)
                }
            }
            ForEach(Array((showAll ? rows : Array(rows.prefix(Self.shortList))).enumerated()), id: \.element.id) { index, line in
                NavigationLink(value: AgentRoute(id: line.key)) {
                    AgentRow(line: line, scale: Double(line.games) / Double(most), index: index)
                }
                .buttonStyle(RowPressStyle())
            }
            if rows.count > Self.shortList {
                SeeAllButton(count: rows.count, expanded: $showAll)
            }
        }
        .padding(.top, 16)
    }
}

/// One bar split by role, sized by games, with each role's games and win % under it.
private struct RoleSplit: View {
    @Environment(MatchesModel.self) private var matches
    let lines: [CareerStats.Line]
    @State private var grown = false

    private struct Role: Identifiable {
        let name: String
        let short: String
        let color: Color
        var games = 0
        var wins = 0
        var id: String { name }
    }

    private var roles: [Role] {
        var roles = [
            Role(name: "Duelist", short: "Duelist", color: Theme.attack),
            Role(name: "Initiator", short: "Init", color: Theme.gold),
            Role(name: "Sentinel", short: "Sent", color: Theme.defense),
            Role(name: "Controller", short: "Ctrl", color: Theme.ability),
        ]
        for line in lines {
            guard let role = matches.assets?.agent(line.key)?.role,
                  let index = roles.firstIndex(where: { $0.name == role }) else { continue }
            roles[index].games += line.games
            roles[index].wins += line.wins
        }
        return roles.filter { $0.games > 0 }
    }

    var body: some View {
        let roles = roles
        let total = max(roles.reduce(0) { $0 + $1.games }, 1)
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Roles")
            GeometryReader { proxy in
                let room = proxy.size.width - CGFloat(max(roles.count - 1, 0)) * 3
                HStack(spacing: 3) {
                    ForEach(roles) { role in
                        Rectangle()
                            .fill(role.color)
                            .frame(width: room * CGFloat(role.games) / CGFloat(total))
                    }
                }
                .scaleEffect(x: grown ? 1 : 0.02, anchor: .leading)
            }
            .frame(height: 3)
            HStack(alignment: .top, spacing: 18) {
                ForEach(roles) { role in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(role.short).smallEyebrow(role.color)
                        Text(role.games >= 3 ? "\(role.games) · \(Int((Double(role.wins) / Double(role.games) * 100).rounded()))%" : "\(role.games)")
                            .font(.system(size: 14, weight: .semibold).monospacedDigit())
                            .foregroundStyle(Theme.text)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .statSection()
        .onAppear {
            withAnimation(.growIn.delay(0.25)) { grown = true }
        }
    }
}

private struct MainAgentCard: View {
    @Environment(MatchesModel.self) private var matches
    let line: CareerStats.Line

    var body: some View {
        let agent = matches.assets?.agent(line.key)
        HStack(alignment: .bottom, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Main").eyebrow()
                Text(agent?.name ?? "Agent")
                    .font(Theme.serif(44))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                HStack(spacing: 6) {
                    Text("\(line.winRate)%").foregroundStyle(line.winRate >= 50 ? Theme.win : Theme.loss)
                    Text("· \(StatText.kd(line.kd)) K/D · \(StatText.number(line.performance)) PS").foregroundStyle(Theme.textDim)
                }
                .font(.system(size: 14, weight: .medium).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            Spacer(minLength: 0)
            FillImage(url: agent?.portrait ?? agent?.icon, alignment: .top)
                .frame(width: 140, height: 152)
                .mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))
        }
        .frame(maxWidth: .infinity)
        .background {
            RadialGradient(colors: [(agent?.tint ?? Theme.fallbackTier).opacity(0.3), .clear], center: .bottomTrailing,
                           startRadius: 0, endRadius: 240)
        }
        .galleryCard(radius: Theme.heroRadius)
        .clipShape(.rect(cornerRadius: Theme.heroRadius))
    }
}

private struct AgentRow: View {
    @Environment(MatchesModel.self) private var matches
    let line: CareerStats.Line
    let scale: Double
    let index: Int

    var body: some View {
        let agent = matches.assets?.agent(line.key)
        HStack(spacing: 14) {
            RemoteImage(url: agent?.icon)
                .frame(width: 42, height: 42)
                .background(Theme.surface)
                .clipShape(.circle)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(agent?.name ?? "Agent")
                        .font(Theme.serif(21))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    Text(StatText.wins(line.wins, line.games))
                        .font(.system(size: 12.5).monospacedDigit())
                        .foregroundStyle(Theme.textDim)
                }
                WinLossBar(wins: line.wins, losses: line.games - line.wins, scale: scale, delay: Double(index) * 0.04)
            }
            Text("\(line.winRate)%")
                .foregroundStyle(line.winRate >= 50 ? Theme.win : Theme.loss)
                .frame(width: 46, alignment: .trailing)
            Text(StatText.kd(line.kd))
                .foregroundStyle(Theme.text)
                .frame(width: 40, alignment: .trailing)
        }
        .font(.system(size: 14, weight: .semibold).monospacedDigit())
        .frame(height: 64)
        .contentShape(.rect)
        .hairlineBelow()
    }
}
