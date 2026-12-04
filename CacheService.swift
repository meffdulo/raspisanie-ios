import Foundation

@MainActor
final class CacheService {
    static let shared = CacheService()
    private let userDefaults = UserDefaults.standard
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private init() {}
    
    func save(_ snapshot: Snapshot, forKey key: String) { do { userDefaults.set(try encoder.encode(snapshot), forKey: key) } catch { print("Cache save failed: \(error)") } }
    func loadSnapshot(forKey key: String) -> Snapshot? { guard let data = userDefaults.data(forKey: key) else { return nil }; return try? decoder.decode(Snapshot.self, from: data) }
    func saveError(_ error: String, forKey key: String) { userDefaults.set(error, forKey: "\(key):error") }
    func loadError(forKey key: String) -> String? { userDefaults.string(forKey: "\(key):error") }
    func removeError(forKey key: String) { userDefaults.removeObject(forKey: "\(key):error") }
    
    func pruneCache(currentWeek: Date) {
        let cal = Calendar.current
        let monthKey = "\(cal.component(.year, from: currentWeek))-\(cal.component(.month, from: currentWeek))"
        guard userDefaults.string(forKey: StorageKeys.lastCacheCleanup.rawValue) != monthKey else { return }
        let monday = ScheduleService.monday(currentWeek)
        let expiredKeys = userDefaults.dictionaryRepresentation().keys.filter { key in
            guard key.hasPrefix("v3:") || key.hasPrefix("v4:") else { return false }
            let comps = key.split(separator: ":"); guard comps.count >= 4, let weekDate = parseWeek(from: String(comps.last!)) else { return false }
            return weekDate < monday
        }
        for key in expiredKeys { userDefaults.removeObject(forKey: key); userDefaults.removeObject(forKey: "\(key):error") }
        for key in ["week_date","week_group","week_faculty","week_group_id","week_data","week_updated","week_error","cached_date","cached_body","cached_group","updated","error"] { userDefaults.removeObject(forKey: key) }
        userDefaults.set(monthKey, forKey: StorageKeys.lastCacheCleanup.rawValue)
    }
    private func parseWeek(from string: String) -> Date? { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Europe/Moscow"); return f.date(from: string) }
}
