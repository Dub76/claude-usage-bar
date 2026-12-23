import Foundation

/// Plan limits as Claude Code passes them to its status line; statusline.sh stores them in this file.
public struct Limits: Decodable, Equatable, Sendable {
    public struct Window: Decodable, Equatable, Sendable {
        let usedPercentage: Double
        let resetsAt: Double

        public init(usedPercentage: Double, resetsAt: Double) {
            (self.usedPercentage, self.resetsAt) = (usedPercentage, resetsAt)
        }

        public var reset: Date { plausibleDate(resetsAt) }
        /// 0 once the window has been reset, even if Claude Code has not reported since.
        public func percent(at now: Date) -> Double { now >= reset ? 0 : min(max(usedPercentage, 0), 100) }
    }

    public let fiveHour: Window?
    public let sevenDay: Window?
    let updatedAt: Double
    public var updated: Date { plausibleDate(updatedAt) }

    public init(fiveHour: Window?, sevenDay: Window?, updatedAt: Double) {
        (self.fiveHour, self.sevenDay, self.updatedAt) = (fiveHour, sevenDay, updatedAt)
    }

    public static let file = URL.applicationSupportDirectory.appending(path: "ClaudeUsageBar/limits.json")

    public static func load(from url: URL = file) -> Limits? {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return (try? Data(contentsOf: url)).flatMap { try? decoder.decode(Limits.self, from: $0) }
    }

    /// The limit that is closest to running out.
    public func highestPercent(at now: Date) -> Double? {
        [fiveHour, sevenDay].compactMap { $0?.percent(at: now) }.max()
    }
}

/// A damaged file must not end the app: dates outside 1970 to 2096 cannot be formatted safely.
private func plausibleDate(_ seconds: Double) -> Date { Date(timeIntervalSince1970: min(max(seconds, 0), 4_000_000_000)) }

public enum Level: Sendable {
    case calm, elevated, critical

    public init(percent: Double) {
        self = percent < 60 ? .calm : percent < 85 ? .elevated : .critical
    }
}

/// 950, 239 Tsd., 78,2 Mio.
public func shortCount(_ n: Int) -> String {
    let german = Locale(identifier: "de_DE")
    if n < 1000 { return "\(n)" }
    if n < 999_500 { return "\(Int((Double(n) / 1000).rounded())) Tsd." }
    return (Double(n) / 1_000_000).formatted(.number.precision(.fractionLength(0...1)).locale(german)) + " Mio."
}
