import Foundation

public struct CachedSchedule: Codable, Sendable {
    public let week: ScheduleWeek
    public let updatedAt: Date
}

public actor ScheduleCache {
    private struct Entry: Codable {
        let selection: ScheduleSelection
        let monday: Date
        let snapshot: CachedSchedule
    }

    public static let shared = ScheduleCache()
    private let file: URL
    private var entries: [Entry]?

    public init(file: URL = URL.cachesDirectory.appendingPathComponent("ShhSchedule/rsreu-v1.json")) {
        self.file = file
    }

    public func snapshot(for selection: ScheduleSelection, monday: Date) -> CachedSchedule? {
        read().first { $0.selection == selection && $0.monday == monday }?.snapshot
    }

    public func store(_ week: ScheduleWeek, for selection: ScheduleSelection, monday: Date) throws {
        var all = read().filter { $0.selection != selection || $0.monday != monday }
        all.insert(Entry(selection: selection, monday: monday, snapshot: .init(week: week, updatedAt: Date())), at: 0)
        all = Array(all.prefix(40))
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(all).write(to: file, options: .atomic)
        entries = all
    }

    private func read() -> [Entry] {
        if let entries { return entries }
        let stored = (try? JSONDecoder().decode([Entry].self, from: Data(contentsOf: file))) ?? []
        entries = stored
        return stored
    }
}
