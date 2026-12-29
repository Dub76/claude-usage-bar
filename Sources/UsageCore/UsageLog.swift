import Foundation

public struct Tokens: Equatable, Sendable {
    public var input = 0, output = 0, cacheRead = 0, cacheWrite = 0

    public init(input: Int = 0, output: Int = 0, cacheRead: Int = 0, cacheWrite: Int = 0) {
        (self.input, self.output, self.cacheRead, self.cacheWrite) = (input, output, cacheRead, cacheWrite)
    }

    static func += (a: inout Tokens, b: Tokens) {
        a.input += b.input
        a.output += b.output
        a.cacheRead += b.cacheRead
        a.cacheWrite += b.cacheWrite
    }
}

public struct UsageSummary: Equatable, Sendable {
    public struct Day: Equatable, Identifiable, Sendable {
        public let id: Date
        public let tokens: Tokens
        public init(id: Date, tokens: Tokens) { (self.id, self.tokens) = (id, tokens) }
    }
    public struct Project: Equatable, Identifiable, Sendable {
        public let id: String
        public let output: Int
        public init(id: String, output: Int) { (self.id, self.output) = (id, output) }
    }
    /// The last seven days, oldest first; the last one is today.
    public var days: [Day] = []
    /// Projects of these seven days, most output tokens first.
    public var projects: [Project] = []
    public var today: Tokens { days.last?.tokens ?? Tokens() }

    public init(days: [Day] = [], projects: [Project] = []) { (self.days, self.projects) = (days, projects) }
}

/// Sums the token usage in the session logs of Claude Code. The logs only grow, so each refresh reads just the new part.
public actor UsageLog {
    private struct Line: Decodable {
        struct Message: Decodable {
            struct Usage: Decodable {
                let input_tokens, output_tokens, cache_read_input_tokens, cache_creation_input_tokens: Int?
            }
            let id: String?
            let usage: Usage?
        }
        let message: Message?
        let requestId: String?
        let timestamp: String?
        let cwd: String?
    }
    private struct Record {
        let date: Date
        let project: String
        let tokens: Tokens
    }

    private let root: URL
    private let calendar: Calendar
    private let partSize: Int
    private var offsets: [String: UInt64] = [:]
    private var records: [String: Record] = [:]

    public init(root: URL, calendar: Calendar = .current, partSize: Int = 4 << 20) {
        self.root = root
        self.partSize = partSize
        self.calendar = calendar
    }

    public func refresh(now: Date = Date()) -> UsageSummary {
        let today = calendar.startOfDay(for: now)
        let days = (-6...0).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let start = days[0]
        records = records.filter { $0.value.date >= start }

        let keys: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey]
        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: keys)
        while let url = files?.nextObject() as? URL {
            guard url.pathExtension == "jsonl", let values = try? url.resourceValues(forKeys: Set(keys)),
                  let modified = values.contentModificationDate, modified >= start, let size = values.fileSize else { continue }
            // In parts, because all files together can be hundreds of megabytes. Each part is freed before the next one.
            while autoreleasepool(invoking: { readPart(of: url, size: UInt64(size), since: start) }) {}
        }

        var perDay: [Date: Tokens] = [:], perProject: [String: Int] = [:]
        for record in records.values {
            perDay[calendar.startOfDay(for: record.date), default: Tokens()] += record.tokens
            perProject[record.project, default: 0] += record.tokens.output
        }
        return UsageSummary(
            days: days.map { .init(id: $0, tokens: perDay[$0] ?? Tokens()) },
            projects: perProject.map { .init(id: $0.key, output: $0.value) }
                .sorted { ($0.output, $1.id) > ($1.output, $0.id) }
        )
    }

    /// Returns true if there is more to read.
    private func readPart(of url: URL, size: UInt64, since start: Date) -> Bool {
        var offset = offsets[url.path] ?? 0
        if size < offset { offset = 0 } // replaced by a shorter file
        guard size > offset, let file = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? file.close() }
        guard (try? file.seek(toOffset: offset)) != nil, var data = try? file.read(upToCount: partSize) else { return false }
        // A single line can be longer than a part.
        if data.count == partSize, !data.contains(UInt8(ascii: "\n")), let rest = try? file.readToEnd() { data += rest }
        guard let end = data.lastIndex(of: UInt8(ascii: "\n")) else { return false }
        // A line that is still being written is read next time.
        let next = offset + UInt64(end - data.startIndex + 1)
        offsets[url.path] = next

        let marker = Data("\"usage\"".utf8), decoder = JSONDecoder()
        for line in data[...end].split(separator: UInt8(ascii: "\n")) where line.range(of: marker) != nil {
            guard let entry = try? decoder.decode(Line.self, from: line), let usage = entry.message?.usage, let id = entry.message?.id,
                  let date = entry.timestamp.flatMap({ try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse($0) }),
                  date >= start else { continue }
            // One answer is logged once per content block, each time with the same totals.
            records["\(id) \(entry.requestId ?? "")"] = Record(
                date: date,
                project: entry.cwd.map { ($0 as NSString).lastPathComponent } ?? "–",
                tokens: Tokens(input: plausible(usage.input_tokens), output: plausible(usage.output_tokens),
                               cacheRead: plausible(usage.cache_read_input_tokens), cacheWrite: plausible(usage.cache_creation_input_tokens))
            )
        }
        // The file can grow while it is read. What is beyond `size` waits for the next refresh.
        return data.count >= partSize && next < size
    }

    /// Keeps a damaged log from overflowing the sums, which would end the app.
    private func plausible(_ count: Int?) -> Int { min(max(count ?? 0, 0), 1_000_000_000_000) }
}
