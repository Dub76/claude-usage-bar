import Charts
import ServiceManagement
import SwiftUI
import UsageCore

private let german = Locale(identifier: "de_DE")

struct PanelView: View {
    let limits: Limits?
    let usage: UsageSummary
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            limitSection
            Divider()
            todaySection
            Divider()
            weekSection
            Divider()
            LoginToggle()
            HStack {
                Text("Nur Claude Code auf diesem Mac").foregroundStyle(.secondary)
                Spacer()
                Button("Beenden") { NSApplication.shared.terminate(nil) }
            }
            .font(.caption)
        }
        .padding(16)
        .frame(width: 320)
    }

    // MARK: Limits

    @ViewBuilder private var limitSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Limits", systemImage: "gauge.with.needle").font(.headline)
            if let limits {
                LimitRow(title: "5 Stunden", window: limits.fiveHour, now: now)
                LimitRow(title: "7 Tage", window: limits.sevenDay, now: now)
                Text("Stand: \(limits.updated.formatted(.relative(presentation: .named).locale(german)))")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("Noch keine Werte. Ist die Statuszeile eingerichtet (siehe README), kommen sie mit der nächsten Antwort in Claude Code.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Tokens

    private var todaySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Tokens heute", systemImage: "sun.max").font(.headline)
            HStack(alignment: .top) {
                tokenTile("Ausgabe", usage.today.output, "arrow.up")
                tokenTile("Eingabe", usage.today.input, "arrow.down")
                tokenTile("Cache", usage.today.cacheRead + usage.today.cacheWrite, "internaldrive")
            }
        }
    }

    private func tokenTile(_ title: String, _ count: Int, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(title, systemImage: symbol).font(.caption).foregroundStyle(.secondary)
            Text(shortCount(count)).font(.title3.weight(.semibold)).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var weekSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Ausgabe-Tokens, 7 Tage", systemImage: "chart.bar").font(.headline)
            Chart(usage.days) { day in
                BarMark(x: .value("Tag", day.id, unit: .day), y: .value("Ausgabe-Tokens", day.tokens.output), width: 20)
                    .cornerRadius(4)
                    .foregroundStyle(Color.accentColor)
                    .annotation(position: .top, spacing: 2) {
                        if day.tokens.output > 0 {
                            Text(shortCount(day.tokens.output)).font(.system(size: 9)).foregroundStyle(.secondary).fixedSize()
                        }
                    }
            }
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.abbreviated).locale(german), centered: true)
                }
            }
            .frame(height: 96)
            ForEach(usage.projects.prefix(3)) { project in
                HStack {
                    Label(project.id, systemImage: "folder").lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Text(shortCount(project.output)).monospacedDigit().foregroundStyle(.secondary)
                }
                .font(.callout)
            }
        }
    }
}

private struct LimitRow: View {
    let title: String
    let window: Limits.Window?
    let now: Date

    var body: some View {
        let percent = window?.percent(at: now) ?? 0, level = Level(percent: percent)
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                if window != nil {
                    Image(systemName: level.symbol).foregroundStyle(Color(nsColor: level.nsColor))
                    Text("\(Int(percent.rounded())) %").monospacedDigit().fontWeight(.semibold)
                } else {
                    Text("–").foregroundStyle(.secondary)
                }
            }
            GeometryReader { area in
                Capsule().fill(.quaternary)
                Capsule().fill(Color(nsColor: level.nsColor)).frame(width: area.size.width * min(percent, 100) / 100)
            }
            .frame(height: 6)
            Text(resetText).font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var resetText: String {
        guard let window else { return "Keine Angabe von Claude Code" }
        guard window.reset > now else { return "Zurückgesetzt" }
        let left = Duration.seconds(window.reset.timeIntervalSince(now))
        return "Neu in " + left.formatted(.units(allowed: [.days, .hours, .minutes], width: .abbreviated, maximumUnitCount: 2).locale(german))
    }
}

private struct LoginToggle: View {
    @State private var isOn = false
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Bei der Anmeldung starten", isOn: Binding(get: { isOn }, set: change))
                .toggleStyle(.switch).controlSize(.mini).font(.callout)
            if let problem {
                Text(problem).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear(perform: update) // it can also be changed in System Settings
    }

    private func change(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            update()
        } catch {
            update()
            problem = error.localizedDescription
        }
    }

    private func update() {
        let status = SMAppService.mainApp.status
        isOn = status == .enabled
        problem = status == .requiresApproval ? "Bitte in den Systemeinstellungen unter „Anmeldeobjekte“ erlauben." : nil
    }
}
