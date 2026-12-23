import SwiftUI
import UsageCore

/// Renders the panel and the menu bar label with sample data: USAGE_SNAPSHOT=<folder>.
@MainActor enum Snapshot {
    static func write(to folder: URL) {
        let now = Date(), today = Calendar.current.startOfDay(for: now), at = now.timeIntervalSince1970
        let outputs = [20_942, 0, 6_548, 277_755, 1_229_392, 950, 239_477]
        let usage = UsageSummary(
            days: outputs.enumerated().map { i, n in
                .init(id: Calendar.current.date(byAdding: .day, value: i - 6, to: today)!, tokens: Tokens(input: 666, output: n, cacheRead: 78_012_561, cacheWrite: 854_653))
            },
            projects: [.init(id: "Alpha", output: 512_000), .init(id: "Ein sehr langer Projektname, der nicht passt", output: 98_000), .init(id: "Beta", output: 4_100)]
        )
        let cases: [(String, Limits?)] = [
            ("calm", Limits(fiveHour: .init(usedPercentage: 23.5, resetsAt: at + 8_000), sevenDay: .init(usedPercentage: 41, resetsAt: at + 300_000), updatedAt: at - 60)),
            ("critical", Limits(fiveHour: .init(usedPercentage: 72, resetsAt: at + 1_500), sevenDay: .init(usedPercentage: 100, resetsAt: at + 90_000), updatedAt: at - 7_200)),
            ("none", nil),
        ]
        for (name, limits) in cases {
            for scheme in [ColorScheme.light, .dark] {
                let view = VStack(alignment: .leading) {
                    HStack { MenuBarLabel(percent: limits?.highestPercent(at: now), today: 239_477) }.padding([.top, .leading], 16)
                    PanelView(limits: limits, usage: usage, now: now)
                }
                .background(Color(nsColor: .windowBackgroundColor))
                .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)!.performAsCurrentDrawingAppearance {
                    guard let image = renderer.cgImage else { return }
                    try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?
                        .write(to: folder.appending(path: "\(name)-\(scheme == .dark ? "dark" : "light").png"))
                }
            }
        }
    }
}
