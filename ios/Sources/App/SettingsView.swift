import SwiftUI
import ValorantCore

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage(Prefs.dailyReminder) private var dailyReminder = false
    @State private var wishlistAlerts = SharedState.alerts.wishlistEnabled
    @State private var confirmSignOut = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ScreenTitle(kicker: "DailyStore \(Bundle.main.versionString)", title: "Settings")
                        .padding(.top, 12)

                    section("Account")
                    SettingsRow("Riot account", value: model.phase == .signedOut ? "Signed out" : "Signed in")
                    if let shard = model.shard { SettingsRow("Region", value: shard.uppercased()) }
                    SettingsRow("Store resets", value: "\(StoreClock.localResetTime()) your time")
                    SettingsRow("Store history", value: historySummary)
                    Button {
                        Task { await model.refresh(force: true) }
                    } label: {
                        SettingsRow("Refresh store now", symbol: "arrow.clockwise")
                    }
                    .buttonStyle(RowPressStyle())
                    .disabled(model.phase == .loading || model.phase == .signedOut)

                    section("Notifications")
                    Toggle("Daily reset reminder", isOn: $dailyReminder)
                        .toggleStyle(IvoryToggleStyle())
                    Toggle("Wishlist alerts", isOn: $wishlistAlerts)
                        .toggleStyle(IvoryToggleStyle())
                    footnote("The reminder fires at \(StoreClock.localResetTime()) every day and follows your timezone. Wishlist alerts are sent when the widget or background refresh finds a wishlisted skin, so they can arrive a little after the reset.")

                    section("Troubleshooting")
                    NavigationLink { DiagnosticsView() } label: { SettingsRow("Diagnostics", symbol: "chevron.right") }
                        .buttonStyle(RowPressStyle())
                    #if DEBUG
                    NavigationLink { WidgetGallery() } label: { SettingsRow("Widget previews", symbol: "chevron.right") }
                        .buttonStyle(RowPressStyle())
                    #endif

                    signOutButton
                        .padding(.top, 32)
                    footnote("Signing out deletes the saved Riot session from this iPhone's Keychain. It never leaves the device.")
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .background(PageBackground())
            .toolbarVisibility(.hidden, for: .navigationBar)
            .confirmationDialog("Sign out of Riot?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button("Sign out", role: .destructive) { Task { await model.signOut() } }
            } message: {
                Text("You'll need to log in again, and the widget will stop updating until you do.")
            }
            .onChange(of: dailyReminder) { _, on in
                Task {
                    if on, !(await Notifier.requestPermission()) { dailyReminder = false; return }
                    await Notifier.scheduleDailyReset(enabled: on)
                }
            }
            .onChange(of: wishlistAlerts) { _, on in
                var alerts = SharedState.alerts
                alerts.wishlistEnabled = on
                SharedState.alerts = alerts
                if on { Task { _ = await Notifier.requestPermission() } }
            }
        }
    }
}

extension SettingsView {
    private var signOutButton: some View {
        Button { confirmSignOut = true } label: {
            Text("Sign out")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.loss)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Theme.heart.opacity(0.16), in: .capsule)
        }
        .buttonStyle(PressableStyle())
        .disabled(model.phase == .signedOut)
        .opacity(model.phase == .signedOut ? 0.4 : 1)
    }

    private func section(_ title: String) -> some View {
        SectionLabel(title)
            .padding(.top, 30)
            .padding(.bottom, 4)
    }

    private func footnote(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12.5))
            .foregroundStyle(Theme.textDim)
            .padding(.top, 12)
    }

    private var historySummary: String {
        let days = model.historyDays
        guard let first = days.first else { return "Not started" }
        return days.count == 1 ? "1 day, since \(first)" : "\(days.count) days, since \(first)"
    }
}

/// A hairline row: label, then a value or a trailing symbol.
private struct SettingsRow: View {
    let label: String
    var value: String?
    var symbol: String?

    init(_ label: String, value: String? = nil, symbol: String? = nil) {
        self.label = label
        self.value = value
        self.symbol = symbol
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.system(size: 16))
                .foregroundStyle(Theme.text)
            Spacer(minLength: 8)
            if let value {
                Text(value)
                    .font(.system(size: 14).monospacedDigit())
                    .foregroundStyle(Theme.textDim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textDim)
            }
        }
        .frame(height: 54)
        .contentShape(.rect)
        .hairlineBelow()
    }
}

/// The system switch keeps a white knob, which disappears on an ivory track.
private struct IvoryToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { configuration.isOn.toggle() }
        } label: {
            HStack {
                configuration.label
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.text)
                Spacer(minLength: 8)
                Capsule()
                    .fill(configuration.isOn ? Theme.text : Theme.surface)
                    .overlay(Capsule().strokeBorder(Theme.text.opacity(configuration.isOn ? 0 : 0.4), lineWidth: 1))
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(configuration.isOn ? Theme.ground : Theme.textDim)
                            .padding(4)
                    }
                    .frame(width: 52, height: 30)
            }
            .frame(height: 54)
            .contentShape(.rect)
            .hairlineBelow()
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: configuration.isOn)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.switch)
        }
    }
}

struct DiagnosticsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List(Array(model.log.enumerated().reversed()), id: \.offset) { _, line in
            Text(line)
                .font(.caption.monospaced())
                .foregroundStyle(Theme.textDim)
                .listRowBackground(Color.clear)
                .listRowSeparatorTint(Theme.hairline)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(PageBackground())
        .overlay {
            if model.log.isEmpty { ContentUnavailableView("No activity yet", systemImage: "stethoscope") }
        }
        .navigationTitle("Diagnostics")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension Bundle {
    var versionString: String {
        let version = object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(version) (\(build))"
    }
}
