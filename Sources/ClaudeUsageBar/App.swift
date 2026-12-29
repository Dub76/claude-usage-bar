import AppKit
import SwiftUI
import UsageCore

@main
struct ClaudeUsageBarApp: App {
    @State private var model = UsageModel()

    init() {
        // For checking the design: writes the panel as images and quits.
        if let folder = ProcessInfo.processInfo.environment["USAGE_SNAPSHOT"] {
            Snapshot.write(to: URL(filePath: folder))
            exit(0)
        }
    }

    var body: some Scene {
        MenuBarExtra {
            LivePanel(model: model)
        } label: {
            LiveLabel(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}

// Views of their own, so that new values do not rebuild the whole menu bar item.
private struct LivePanel: View {
    let model: UsageModel

    var body: some View {
        PanelView(limits: model.limits, usage: model.usage, now: model.now)
            .onAppear { model.isPanelOpen = true }
            .onDisappear { model.isPanelOpen = false }
    }
}

private struct LiveLabel: View {
    let model: UsageModel
    var body: some View { MenuBarLabel(percent: model.percent, today: model.today) }
}

@MainActor @Observable
final class UsageModel {
    // For the menu bar. Only set when they change, because drawing there costs more than reading the values.
    private(set) var percent: Double?
    /// Output tokens, only shown without limits.
    private(set) var today = 0
    // For the panel. Only kept up to date while it is open, because macOS keeps the closed panel and would draw it again.
    private(set) var limits: Limits?
    private(set) var usage = UsageSummary()
    private(set) var now = Date()
    @ObservationIgnored var isPanelOpen = false {
        didSet {
            guard isPanelOpen else { return }
            (limits, now) = (Limits.load(), Date()) // at once, reading the logs takes a moment
            Task { await refresh() }
        }
    }
    @ObservationIgnored private let log = UsageLog(root: URL.homeDirectory.appending(path: ".claude/projects"))

    init() {
        Task {
            await refresh()
            // Reads the logs of the last week once, so that the panel opens with values.
            usage = await log.refresh()
            while true {
                try? await Task.sleep(for: .seconds(30), tolerance: .seconds(5))
                await refresh()
            }
        }
    }

    private func refresh() async {
        let newLimits = Limits.load(), newPercent = newLimits?.highestPercent(at: Date())?.rounded()
        if isPanelOpen || newPercent == nil {
            let summary = await log.refresh()
            if newPercent == nil, today != summary.today.output { today = summary.today.output }
            if isPanelOpen { (usage, limits, now) = (summary, newLimits, Date()) }
        }
        if percent != newPercent { percent = newPercent }
    }
}

struct MenuBarLabel: View {
    let percent: Double?
    let today: Int

    var body: some View {
        // The menu bar shows only one image and one text.
        Image(nsImage: ring(percent: percent))
        Text(percent.map { "\(Int($0.rounded())) %" } ?? shortCount(today))
            .accessibilityLabel(percent.map { "Claude-Limit zu \(Int($0.rounded())) Prozent verbraucht" } ?? "Claude heute \(shortCount(today)) Ausgabe-Tokens")
    }

    private func ring(percent: Double?) -> NSImage {
        NSImage(size: NSSize(width: 16, height: 16), flipped: false) { rect in
            let center = NSPoint(x: rect.midX, y: rect.midY), radius = 5.5
            let track = NSBezierPath()
            track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
            track.lineWidth = 3
            NSColor.tertiaryLabelColor.setStroke()
            track.stroke()
            if let percent, percent > 0 {
                let arc = NSBezierPath()
                arc.appendArc(withCenter: center, radius: radius, startAngle: 90, endAngle: 90 - 3.6 * min(percent, 100), clockwise: true)
                arc.lineWidth = 3
                Level(percent: percent).nsColor.setStroke()
                arc.stroke()
            }
            return true
        }
    }
}

extension Level {
    var nsColor: NSColor {
        switch self {
        case .calm: .systemGreen
        case .elevated: .systemOrange
        case .critical: .systemRed
        }
    }
    var symbol: String {
        switch self {
        case .calm: "checkmark.circle.fill"
        case .elevated: "exclamationmark.circle.fill"
        case .critical: "exclamationmark.triangle.fill"
        }
    }
}
