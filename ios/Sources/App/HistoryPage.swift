import Charts
import SwiftUI
import ValorantCore

struct HistoryPage: View {
    @Environment(MatchesModel.self) private var matches
    let zoom: Namespace.ID

    private struct Day: Identifiable {
        let id: Date
        var games: [(index: Int, summary: MatchSummary)]
    }

    /// The shown games split by calendar day, keeping each row's position for its entrance delay.
    private var days: [Day] {
        let calendar = Calendar.current
        var days: [Day] = []
        for (index, summary) in matches.shown.enumerated() {
            let day = calendar.startOfDay(for: summary.start)
            if days.last?.id == day {
                days[days.count - 1].games.append((index, summary))
            } else {
                days.append(Day(id: day, games: [(index, summary)]))
            }
        }
        return days
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if case let .failed(message) = matches.phase {
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.loss)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .galleryCard(radius: Theme.tileRadius)
                    .padding(.top, 14)
            }
            if let rank = matches.rank {
                RankBlock(rank: rank, updates: matches.updates)
                    .padding(.top, 18)
                    .develop()
            }
            if matches.summaries.isEmpty && matches.pending.isEmpty {
                if matches.phase == .syncing {
                    Text("Loading your matches…")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.textDim)
                        .padding(.top, 20)
                    ForEach(0..<3, id: \.self) { _ in
                        HStack(spacing: 14) {
                            Skeleton(radius: Theme.tileRadius).frame(width: 92, height: 56)
                            VStack(alignment: .leading, spacing: 8) {
                                Skeleton(radius: 4).frame(width: 110, height: 18)
                                Skeleton(radius: 4).frame(width: 160, height: 11)
                            }
                        }
                        .frame(height: 78)
                    }
                } else {
                    ContentUnavailableView("No matches yet", systemImage: "scope",
                                           description: Text("Play a game, then pull down to refresh."))
                        .padding(.top, 20)
                }
            } else if matches.filtered.isEmpty && matches.shownPending.isEmpty {
                EmptyScope().padding(.top, 18)
            }
            ForEach(matches.shownPending) { entry in
                PendingMatchRow(entry: entry)
            }
            ForEach(days) { day in
                DayHeader(day: day.id, games: day.games.map(\.summary))
                    .padding(.top, 20)
                    .padding(.bottom, 2)
                    .develop(delay: 0.08)
                ForEach(day.games, id: \.summary.id) { index, summary in
                    NavigationLink(value: MatchRoute(id: summary.id)) {
                        MatchRow(summary: summary)
                            .matchedTransitionSource(id: summary.id, in: zoom)
                    }
                    .buttonStyle(RowPressStyle())
                    .develop(delay: 0.12 + Double(min(index, 6)) * 0.07)
                    .onAppear {
                        if summary.id == matches.shown.last?.id { Task { await matches.loadMore() } }
                    }
                }
            }
            footer
        }
    }

    @ViewBuilder
    private var footer: some View {
        if matches.loadingOlder {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small).tint(Theme.textDim)
                Text("Asking Riot for older games…").font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(Theme.textDim)
            .frame(maxWidth: .infinity)
            .padding(.top, 14)
        } else if matches.reachedEnd, matches.shown.count == matches.filtered.count, !matches.summaries.isEmpty {
            Text("That's everything Riot still lists. Every game loaded here stays saved on this iPhone.")
                .font(.caption)
                .foregroundStyle(Theme.textFaint)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 14)
        }
    }
}

/// Rows dim while pressed rather than shrinking, so a list doesn't wobble under the finger.
struct RowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.65 : 1)
            .animation(.easeOut(duration: 0.2), value: configuration.isPressed)
    }
}

/// "Today" in italic serif, the day's record at the right.
private struct DayHeader: View {
    let day: Date
    let games: [MatchSummary]

    private var title: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "Today" }
        if calendar.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
    }

    private var record: String {
        let wins = games.filter { $0.outcome.isWin }.count
        let losses = games.filter { $0.outcome == .loss }.count
        var parts = ["\(wins)W \(losses)L"]
        let rr = games.compactMap(\.rrEarned)
        if !rr.isEmpty { parts.append("\(StatText.signed(rr.reduce(0, +))) RR") }
        let kills = games.reduce(0) { $0 + $1.kills }
        let deaths = games.reduce(0) { $0 + $1.deaths }
        parts.append("\(StatText.kd(Double(kills) / Double(max(deaths, 1)))) K/D")
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(Theme.serif(21, italic: true))
                .foregroundStyle(Theme.text)
            Spacer(minLength: 8)
            Text(record)
                .font(.system(size: 12.5).monospacedDigit())
                .foregroundStyle(Theme.textDim)
                .lineLimit(1)
        }
    }
}

/// Emblem, tier and RR, with the RR bar and the recent trend under them.
struct RankBlock: View {
    @Environment(MatchesModel.self) private var matches
    let rank: RankStatus
    let updates: [CompetitiveUpdate]

    private var tier: MatchAssets.RankTier? { matches.assets?.tier(rank.tier) }

    /// Below Immortal a rank is 100 RR wide; above it the ladder works differently, so nothing is promised.
    private var toNext: String? {
        guard rank.isRanked, rank.tier < 24, let next = matches.assets?.tier(rank.tier + 1) else { return nil }
        return "\(max(0, 100 - rank.rr)) to \(next.name)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(rank.act ?? "Current act").eyebrow()
            HStack(spacing: 12) {
                RemoteImage(url: tier?.icon)
                    .frame(width: 56, height: 56)
                Text(rank.isRanked ? (tier?.name ?? "Rank \(rank.tier)") : "Unranked")
                    .font(Theme.serif(32))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 8)
                if rank.isRanked {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(rank.rr)")
                            .font(Theme.serif(42))
                            .foregroundStyle(Theme.text)
                            .contentTransition(.numericText())
                        Text("RR").eyebrow()
                    }
                }
            }
            .padding(.top, 6)
            if rank.isRanked {
                GrowBar(fraction: min(Double(rank.rr) / 100, 1))
                    .padding(.top, 12)
            }
            HStack {
                if rank.games > 0 {
                    Text("\(rank.wins) wins · \(rank.games - rank.wins) losses")
                }
                Spacer(minLength: 8)
                if let toNext { Text(toNext) }
            }
            .font(.system(size: 12.5).monospacedDigit())
            .foregroundStyle(Theme.textDim)
            .padding(.top, 8)
            if updates.count >= 2 {
                RRTrend(updates: Array(updates.prefix(20).reversed()))
                    .frame(height: 56)
                    .padding(.top, 14)
            }
        }
    }
}

/// A 2 pt ivory bar on a hairline track that grows from zero when it appears.
struct GrowBar: View {
    let fraction: Double
    var color: Color = Theme.text
    @State private var shown = false

    var body: some View {
        GeometryReader { proxy in
            Rectangle().fill(Theme.hairlineStrong)
                .overlay(alignment: .leading) {
                    Rectangle().fill(color).frame(width: proxy.size.width * (shown ? fraction : 0))
                }
        }
        .frame(height: 2)
        .onAppear {
            withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.9).delay(0.25)) { shown = true }
        }
        .accessibilityHidden(true)
    }
}

/// RR over recent ranked games, drawn left to right when it appears.
struct RRTrend: View {
    let updates: [CompetitiveUpdate]
    @State private var reveal: CGFloat = 0

    private var domain: ClosedRange<Int> {
        let values = updates.map(\.ladder)
        return (values.min()! - 15)...(values.max()! + 15)
    }

    var body: some View {
        Chart(Array(updates.enumerated()), id: \.offset) { index, update in
            AreaMark(x: .value("Game", index), yStart: .value("Floor", domain.lowerBound), yEnd: .value("RR", update.ladder))
                .foregroundStyle(LinearGradient(colors: [Theme.text.opacity(0.12), .clear], startPoint: .top, endPoint: .bottom))
                .interpolationMethod(.catmullRom)
            LineMark(x: .value("Game", index), y: .value("RR", update.ladder))
                .foregroundStyle(Theme.text)
                .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.catmullRom)
            if index == updates.count - 1 {
                PointMark(x: .value("Game", index), y: .value("RR", update.ladder))
                    .foregroundStyle(Theme.text)
                    .symbolSize(36)
            }
        }
        .chartYScale(domain: domain)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .mask(alignment: .leading) {
            GeometryReader { proxy in
                Rectangle().frame(width: proxy.size.width * reveal)
            }
        }
        .onAppear {
            withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 1.2).delay(0.2)) { reveal = 1 }
        }
        .accessibilityLabel("Rank rating over the last \(updates.count) ranked games")
    }
}

/// One game as a hairline row: map thumbnail with the agent on its corner, map and result, the
/// player's line, and the score over the RR change.
struct MatchRow: View {
    @Environment(MatchesModel.self) private var matches
    let summary: MatchSummary

    private var agent: MatchAssets.AgentInfo? { matches.assets?.agent(summary.agent) }
    private var map: MatchAssets.MapInfo? { matches.assets?.map(summary.mapURL) }
    private var digest: MatchDigest? { matches.digest(summary.id) }

    private var meta: String {
        var parts = [agent?.name ?? "Agent", summary.start.formatted(date: .omitted, time: .shortened)]
        // With one queue picked the header already names it.
        if matches.scope.queue == nil {
            parts.insert(matches.shortQueueName(summary.isCustom ? MatchesModel.customFilter : summary.queue), at: 0)
        }
        return " · " + parts.joined(separator: " · ")
    }

    private var line: String {
        let rating = summary.performance.map { "\($0) PS" } ?? (summary.acs > 0 ? "\(summary.acs) ACS" : "– PS")
        let headshots = StatText.percent(digest?.shots.percent(\.head).map { Int($0.rounded()) })
        return "\(summary.kills)/\(summary.deaths)/\(summary.assists) · \(rating) · \(headshots) HS · \(StatText.number(digest?.adr)) ADR"
    }

    private var badge: (text: String, color: Color)? {
        guard let digest else { return nil }
        if digest.isMVP { return ("Match MVP", Theme.gold) }
        if digest.teamPlace == 1 { return ("Team MVP", Theme.gold) }
        return digest.teamPlace.map { (MatchOutcome.ordinal($0), Theme.textDim) }
    }

    var body: some View {
        HStack(spacing: 14) {
            thumbnail
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(map?.name ?? "Map")
                        .font(Theme.serif(23))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    if let badge {
                        Text(badge.text)
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(0.9)
                            .textCase(.uppercase)
                            .foregroundStyle(badge.color)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
                Text("\(Text(summary.outcome.label.capitalized).foregroundStyle(summary.outcome.color))\(meta)")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.textDim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(line)
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(Theme.textDim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 0) {
                if let mine = summary.mine, let theirs = summary.theirs {
                    Text("\(mine)–\(theirs)")
                        .font(Theme.serif(30))
                        .foregroundStyle(summary.outcome == .loss ? Theme.textDim : Theme.text)
                        .fixedSize()
                }
                if let rr = summary.rrEarned {
                    Text("\(StatText.signed(rr)) RR")
                        .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(rr >= 0 ? Theme.win : Theme.loss)
                        .fixedSize()
                }
            }
        }
        .frame(height: 78)
        .contentShape(.rect)
        .hairlineBelow()
    }

    private var thumbnail: some View {
        FillImage(url: map?.banner)
            .frame(width: 92, height: 56)
            .overlay(alignment: .leading) { summary.outcome.color.frame(width: 3) }
            .clipShape(.rect(cornerRadius: Theme.tileRadius))
            .overlay(alignment: .bottomTrailing) {
                RemoteImage(url: agent?.icon)
                    .frame(width: 28, height: 28)
                    .background(Theme.surface)
                    .clipShape(.circle)
                    .overlay(Circle().strokeBorder(Theme.ground, lineWidth: 2))
                    .offset(x: 6, y: 6)
            }
    }
}

/// Riot has listed the game but its details are still downloading.
struct PendingMatchRow: View {
    @Environment(MatchesModel.self) private var matches
    let entry: HistoryEntry

    var body: some View {
        HStack(spacing: 14) {
            Skeleton(radius: Theme.tileRadius).frame(width: 92, height: 56)
            VStack(alignment: .leading, spacing: 6) {
                Skeleton(radius: 4).frame(width: 110, height: 18)
                Text("\(matches.queueName(entry.queue.isEmpty ? MatchesModel.customFilter : entry.queue)) · \(entry.start.formatted(.relative(presentation: .named)))")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.textDim)
            }
            Spacer()
            ProgressView().controlSize(.small).tint(Theme.textDim)
        }
        .frame(height: 78)
        .hairlineBelow()
    }
}

struct RRChip: View {
    let earned: Int

    var body: some View {
        Text("\(StatText.signed(earned)) RR")
            .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
            .foregroundStyle(earned >= 0 ? Theme.win : Theme.loss)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .overlay(Capsule().strokeBorder(Theme.hairlineStrong, lineWidth: 1))
    }
}
