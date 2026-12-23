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
            PanelView(limits: model.limits, usage: model.usage, now: model.now)
                .onAppear { Task { await model.refresh() } }
        } label: {
            MenuBarLabel(percent: model.limits?.highestPercent(at: model.now), today: model.usage.today.output)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor @Observable
final class UsageModel {
    private(set) var limits: Limits?
    private(set) var usage = UsageSummary()
    private(set) var now = Date()
    @ObservationIgnored private let log = UsageLog(root: URL.homeDirectory.appending(path: ".claude/projects"))

    init() {
        Task {
            while true {
                await refresh()
                try? await Task.sleep(for: .seconds(30))
            }
        }
    }

    func refresh() async {
        let summary = await log.refresh()
        (usage, limits, now) = (summary, Limits.load(), Date())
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
