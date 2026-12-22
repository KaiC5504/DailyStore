import SwiftUI
import ValorantCore

struct MatchRoute: Hashable {
    let id: String
}

struct AgentRoute: Hashable {
    let id: String
}

struct MapRoute: Hashable {
    let url: String
}

enum MatchesSection: String, CaseIterable, Identifiable {
    case history, overview, agents, maps, guns, rounds

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

/// Every match and stats screen lives under this one tab: a fixed header with the scope menu,
/// a strip of sections, and the sections side by side so a swipe moves between them.
struct MatchesView: View {
    @Environment(AppModel.self) private var model
    @Environment(MatchesModel.self) private var matches
    @Namespace private var zoom
    @State private var path = NavigationPath()
    @State private var section: MatchesSection? = .history

    var body: some View {
        NavigationStack(path: $path) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    if model.phase == .signedOut {
                        Text("Your games").eyebrow()
                    } else {
                        ScopeMenu()
                    }
                    Text("Matches")
                        .font(Theme.serif(46))
                        .foregroundStyle(Theme.text)
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 8)
                if model.phase == .signedOut {
                    ContentUnavailableView("Sign in to see your matches", systemImage: "person.crop.circle.badge.questionmark")
                        .padding(.top, 40)
                    Spacer()
                } else {
                    SectionStrip(selection: selected)
                        .padding(.top, 10)
                    pages
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(PageBackground())
            .navigationDestination(for: MatchRoute.self) { route in
                MatchDetailView(id: route.id)
                    .navigationTransition(.zoom(sourceID: route.id, in: zoom))
            }
            .navigationDestination(for: AgentRoute.self) { route in
                AgentPage(id: route.id)
            }
            .navigationDestination(for: MapRoute.self) { route in
                MapPage(url: route.url)
            }
            .toolbarVisibility(.hidden, for: .navigationBar)
        }
        .task { await matches.appear(clientVersion: model.snapshot?.clientVersion) }
        #if DEBUG
        .task {
            if let raw = UserDefaults.standard.string(forKey: "DemoSection"), let start = MatchesSection(rawValue: raw) {
                section = start
            }
        }
        .task(id: matches.summaries.count) {
            let defaults = UserDefaults.standard
            guard path.isEmpty else { return }
            if matches.shown.indices.contains(defaults.integer(forKey: "DemoMatch") - 1) {
                path.append(MatchRoute(id: matches.shown[defaults.integer(forKey: "DemoMatch") - 1].id))
            } else if matches.career.agents.indices.contains(defaults.integer(forKey: "DemoAgent") - 1) {
                path.append(AgentRoute(id: matches.career.agents[defaults.integer(forKey: "DemoAgent") - 1].key))
            } else if matches.career.maps.indices.contains(defaults.integer(forKey: "DemoMap") - 1) {
                path.append(MapRoute(url: matches.career.maps[defaults.integer(forKey: "DemoMap") - 1].key))
            }
        }
        #endif
    }

    private var selected: Binding<MatchesSection> {
        Binding(get: { section ?? .history }, set: { new in withAnimation(.smooth) { section = new } })
    }

    private var pages: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(MatchesSection.allCases) { section in
                    ScrollView {
                        page(section)
                            .padding(.horizontal, Theme.gutter)
                            .padding(.top, 4)
                            .padding(.bottom, 110)
                    }
                    .scrollIndicators(.hidden)
                    .refreshable { await matches.refresh() }
                    .containerRelativeFrame(.horizontal)
                    .id(section)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $section)
        .scrollIndicators(.hidden)
    }

    @ViewBuilder
    private func page(_ section: MatchesSection) -> some View {
        switch section {
        case .history: HistoryPage(zoom: zoom)
        case .overview: OverviewPage()
        case .agents: AgentsPage()
        case .maps: MapsPage()
        case .guns: GunsPage()
        case .rounds: RoundsPage()
        }
    }
}

/// Plain text tabs over a hairline, with a 1 pt ivory underline that slides to the selected one.
struct SectionStrip: View {
    @Binding var selection: MatchesSection
    @Namespace private var underline

    var body: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: 22) {
                    ForEach(MatchesSection.allCases) { section in
                        Button {
                            selection = section
                        } label: {
                            Text(section.title)
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundStyle(selection == section ? Theme.text : Theme.textDim)
                                .frame(height: 44)
                                .overlay(alignment: .bottom) {
                                    if selection == section {
                                        Rectangle().fill(Theme.text).frame(height: 1)
                                            .matchedGeometryEffect(id: "underline", in: underline)
                                    }
                                }
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .id(section)
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.26), value: selection)
            }
            .scrollIndicators(.hidden)
            .onChange(of: selection) { _, new in
                withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.3)) { reader.scrollTo(new, anchor: .center) }
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }
    }
}

/// The act and queue every section counts, as the eyebrow over the title.
struct ScopeMenu: View {
    @Environment(MatchesModel.self) private var matches

    var body: some View {
        @Bindable var matches = matches
        Menu {
            Section("Act") {
                Picker("Act", selection: $matches.scope.act) {
                    Text(matches.actLabel).tag(StatsScope.Act.current)
                    Text("All time").tag(StatsScope.Act.all)
                }
                .pickerStyle(.inline)
            }
            Section("Queue") {
                Picker("Queue", selection: $matches.scope.queue) {
                    Text("All").tag(String?.none)
                    ForEach(queues, id: \.self) { queue in
                        Text(matches.queueName(queue)).tag(String?.some(queue))
                    }
                }
                .pickerStyle(.inline)
            }
        } label: {
            HStack(spacing: 5) {
                Text(matches.scopeLabel)
                    .lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
            }
            .eyebrow()
            .frame(minHeight: 28)
            .contentShape(.rect)
        }
    }

    /// The archive's queues, plus the chosen one even when no game of it is saved yet.
    private var queues: [String] {
        var list = matches.queues
        if let chosen = matches.scope.queue, !list.contains(chosen) { list.insert(chosen, at: 0) }
        return list
    }
}
