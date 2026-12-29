import Foundation
import Testing
@testable import UsageCore

private var berlin: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
}
private let now = try! Date("2026-12-23T12:00:00Z", strategy: .iso8601)

private func line(_ id: String, _ time: String, output: Int, cwd: String = "/Users/x/Alpha") -> String {
    #"{"type":"assistant","timestamp":"\#(time)","cwd":"\#(cwd)","requestId":"r\#(id)","message":{"id":"\#(id)","usage":{"input_tokens":2,"output_tokens":\#(output),"cache_read_input_tokens":100,"cache_creation_input_tokens":10}}}"# + "\n"
}

private func makeFolder() throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder.appending(path: "project/subagents"), withIntermediateDirectories: true)
    return folder
}

@Test func countsEachAnswerOnceAndByLocalDay() async throws {
    let root = try makeFolder()
    let text = line("a", "2026-12-23T10:00:00.000Z", output: 5) + line("a", "2026-12-23T10:00:01.000Z", output: 5)
        + line("b", "2026-12-22T23:30:00.000Z", output: 7) // already the 23rd in Berlin
        + line("c", "2026-12-22T10:00:00.000Z", output: 11, cwd: "/Users/x/Beta")
        + line("d", "2026-12-10T10:00:00.000Z", output: 99) // too old
        + "{\"usage\" broken\n"
    try Data(text.utf8).write(to: root.appending(path: "project/s.jsonl"))
    try Data(line("e", "2026-12-23T09:00:00.000Z", output: 1).utf8).write(to: root.appending(path: "project/subagents/t.jsonl"))
    let summary = await UsageLog(root: root, calendar: berlin).refresh(now: now)
    #expect(summary.today == Tokens(input: 6, output: 13, cacheRead: 300, cacheWrite: 30))
    #expect(summary.days.map(\.tokens.output) == [0, 0, 0, 0, 0, 11, 13])
    #expect(summary.projects == [.init(id: "Alpha", output: 13), .init(id: "Beta", output: 11)])
}

@Test func readsAppendedLinesAndWaitsForUnfinishedOnes() async throws {
    let root = try makeFolder(), file = root.appending(path: "project/s.jsonl")
    let log = UsageLog(root: root, calendar: berlin)
    let first = line("a", "2026-12-23T10:00:00.000Z", output: 5), second = line("b", "2026-12-23T10:01:00.000Z", output: 6)
    try Data((first + second.prefix(40)).utf8).write(to: file)
    #expect(await log.refresh(now: now).today.output == 5)
    try Data((first + second).utf8).write(to: file)
    #expect(await log.refresh(now: now).today.output == 11)
}

@Test(arguments: [1, 40, 250, 1000]) func readsLongFilesInParts(partSize: Int) async throws {
    let root = try makeFolder(), file = root.appending(path: "project/s.jsonl")
    let text = (0..<20).map { line("\($0)", "2026-12-23T10:00:00.000Z", output: 1, cwd: "/Users/x/" + String(repeating: "a", count: $0 * 20)) }.joined()
    try Data((text + "{\"unfinished").utf8).write(to: file)
    let log = UsageLog(root: root, calendar: berlin, partSize: partSize)
    #expect(await log.refresh(now: now).today.output == 20)
    try Data((text + line("last", "2026-12-23T10:00:00.000Z", output: 1)).utf8).write(to: file)
    #expect(await log.refresh(now: now).today.output == 21)
}

@Test func missingFolderIsEmpty() async {
    let summary = await UsageLog(root: URL(filePath: "/does/not/exist")).refresh(now: now)
    #expect(summary.days.count == 7 && summary.today == Tokens())
}

@Test func limitsFromStatusLineFile() throws {
    let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try Data(#"{"five_hour":{"used_percentage":23.5,"resets_at":1000},"seven_day":{"used_percentage":41,"resets_at":5000},"updated_at":900.5}"#.utf8).write(to: file)
    let limits = try #require(Limits.load(from: file))
    #expect(limits.highestPercent(at: Date(timeIntervalSince1970: 950)) == 41)
    #expect(limits.fiveHour?.percent(at: Date(timeIntervalSince1970: 1000)) == 0) // reset
    try Data(#"{"updated_at":1}"#.utf8).write(to: file)
    #expect(Limits.load(from: file)?.highestPercent(at: now) == nil)
}

@Test func damagedValuesStayInRange() async throws {
    let root = try makeFolder()
    let text = line("a", "2026-12-23T10:00:00.000Z", output: .max) + line("b", "2026-12-23T10:00:00.000Z", output: .max)
        + line("c", "2026-12-23T10:00:00.000Z", output: -5)
    try Data(text.utf8).write(to: root.appending(path: "project/s.jsonl"))
    #expect(await UsageLog(root: root, calendar: berlin).refresh(now: now).today.output == 2_000_000_000_000)

    let huge = Limits(fiveHour: .init(usedPercentage: 1e300, resetsAt: 1e300), sevenDay: .init(usedPercentage: -1e300, resetsAt: 1e300), updatedAt: -1e300)
    #expect(huge.fiveHour?.percent(at: now) == 100 && huge.sevenDay?.percent(at: now) == 0)
    #expect(huge.fiveHour?.reset == Date(timeIntervalSince1970: 4_000_000_000) && huge.updated == Date(timeIntervalSince1970: 0))
}

@Test func levelsAndCounts() {
    #expect(Level(percent: 59.9) == .calm && Level(percent: 60) == .elevated && Level(percent: 85) == .critical)
    #expect([950, 1000, 239_477, 999_600, 78_212_561].map(shortCount) == ["950", "1 Tsd.", "239 Tsd.", "1 Mio.", "78,2 Mio."])
}
