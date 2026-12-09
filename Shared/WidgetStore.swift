import Foundation
import ScheduleCore

enum WidgetStore {
    private static let group = "group.org.example.shhschedule"
    private static let file = "widget-timetable-v1.json"
    private static var url: URL? {
        let groups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []
        let adjusted = groups.filter { $0 == group || $0.hasPrefix(group + ".") }
        for identifier in [group] + adjusted {
            if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) {
                return url.appendingPathComponent(file)
            }
        }
        return nil
    }

    static func read() -> WidgetSchedule? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WidgetSchedule.self, from: data)
    }

    @discardableResult
    static func record(_ week: ScheduleWeek, label: String, monday: Date, isFallback: Bool) -> Bool {
        guard let url else { return false }
        let previous = read()
        var schedule = previous.flatMap { $0.label == label ? $0 : nil } ?? WidgetSchedule(label: label)
        schedule.record(week, monday: monday, isFallback: isFallback)
        guard schedule != previous, let data = try? JSONEncoder().encode(schedule),
              (try? data.write(to: url, options: .atomic)) != nil else { return false }
        return true
    }

    @discardableResult
    static func clear() -> Bool {
        guard let url else { return false }
        return (try? FileManager.default.removeItem(at: url)) != nil
    }
}
