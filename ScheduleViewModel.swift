import Foundation
import SwiftUI
import Combine

@MainActor
final class ScheduleViewModel: ObservableObject {
    @Published var snapshot: Snapshot?
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var selectedDate = Date()
    @Published var settings = Settings()
    @Published var theme: ScheduleTheme = .shhware
    @Published var language: AppLanguage = .russian
    @Published var font: AppFont = .system
    @Published var showTeachers = false
    @Published var browseMode: BrowseMode?
    @Published var browseStates: [BrowseMode: BrowseState] = [:]
    @Published var browsePending: Set<String> = []
    @Published var browseErrors: [String: String] = [:]
    @Published var showTerminal = false
    @Published var scheduleScrollPosition: CGFloat = 0
    
    var dayLessons: [Lesson]? { var cal = Calendar(identifier: .iso8601); cal.timeZone = TimeZone(identifier: "Europe/Moscow")!; let day = (cal.component(.weekday, from: selectedDate) + 5) % 7; return snapshot?.lessons?.filter { $0.day == day } }
    private let scheduleService = ScheduleService.shared
    private let cacheService = CacheService.shared
    private var cancellables = Set<AnyCancellable>()
    
    init() { loadSettings(); loadSnapshot(); startPeriodicRefresh() }
    
    private func loadSettings() {
        let d = UserDefaults.standard
        settings.group = d.string(forKey: StorageKeys.group.rawValue) ?? "620"
        settings.faculty = d.integer(forKey: StorageKeys.faculty.rawValue) == 0 ? 2 : d.integer(forKey: StorageKeys.faculty.rawValue)
        settings.university = d.string(forKey: StorageKeys.university.rawValue) ?? "rsreu"
        showTeachers = d.bool(forKey: StorageKeys.showTeachers.rawValue)
        if let t = d.string(forKey: StorageKeys.theme.rawValue).flatMap(ScheduleTheme.init) { theme = t }
        if let l = d.string(forKey: StorageKeys.language.rawValue).flatMap(AppLanguage.init) { language = l }
        if let f = d.string(forKey: StorageKeys.font.rawValue).flatMap(AppFont.init) { font = f }
    }
    
    func saveSettings(_ newSettings: Settings, showTeachers: Bool, language: AppLanguage, theme: ScheduleTheme, font: AppFont) {
        let d = UserDefaults.standard
        d.set(newSettings.group, forKey: StorageKeys.group.rawValue)
        d.set(newSettings.faculty, forKey: StorageKeys.faculty.rawValue)
        d.set(newSettings.university, forKey: StorageKeys.university.rawValue)
        d.set(showTeachers, forKey: StorageKeys.showTeachers.rawValue)
        d.set(language.rawValue, forKey: StorageKeys.language.rawValue)
        d.set(theme.rawValue, forKey: StorageKeys.theme.rawValue)
        d.set(font.rawValue, forKey: StorageKeys.font.rawValue)
        let changed = self.settings != newSettings; self.settings = newSettings; self.showTeachers = showTeachers; self.language = language; self.theme = theme; self.font = font
        if changed { selectedDate = Date(); browseMode = nil; loadSnapshot(); refreshSchedule() }
    }
    
    // MARK: - Main Schedule
    
    func loadSnapshot() {
        let week = ScheduleService.monday(selectedDate)
        let key = cacheKey(for: settings, week: week)
        if let cached = cacheService.loadSnapshot(forKey: key) {
            snapshot = cached
            if let error = cacheService.loadError(forKey: key) { snapshot = Snapshot(title: cached.title, lessons: cached.lessons, status: "\(error) / CACHE", parity: cached.parity) }
            if cached.lessons == nil && (cached.status == "Waiting for sync" || cached.status == "Invalid cache; refresh") { refreshSchedule() }
        } else { snapshot = Snapshot(title: "\(settings.group) / \(formattedDate(selectedDate))", lessons: nil, status: "Waiting for sync", parity: ""); refreshSchedule() }
    }
    
    func refreshSchedule() {
        guard !isLoading else { return }
        isLoading = true; errorMessage = nil
        Task {
            do { let week = ScheduleService.monday(selectedDate); let snap = try await scheduleService.refreshSchedule(for: settings, week: week); await MainActor.run { self.snapshot = snap; self.isLoading = false } }
            catch { await MainActor.run { self.errorMessage = error.localizedDescription; self.isLoading = false; self.snapshot = Snapshot(title: self.snapshot?.title ?? "", lessons: self.snapshot?.lessons, status: error.localizedDescription, parity: self.snapshot?.parity ?? "") } }
        }
    }
    
    func changeDate(_ date: Date) { selectedDate = date; if let mode = browseMode { loadBrowseWeek(mode) } else { loadSnapshot() } }
    
    // MARK: - Browse Mode
    
    func switchBrowseMode(_ mode: BrowseMode?) {
        browseMode = mode
        if let mode = mode {
            if browseStates[mode] == nil { browseStates[mode] = BrowseState() }
            if browseStates[mode]?.catalog == nil { loadBrowseCatalog(mode) } else { loadBrowseWeek(mode) }
        } else { loadSnapshot() }
    }
    
    func loadBrowseCatalog(_ mode: BrowseMode) {
        guard var state = browseStates[mode], !state.loading else { return }
        state.loading = true; state.error = ""; browseStates[mode] = state
        let filters = state.filters
        Task {
            do { let catalog = try await scheduleService.loadBrowseCatalog(mode: mode, filters: filters); await MainActor.run { state.loading = false; state.catalog = catalog; self.browseStates[mode] = state } }
            catch { await MainActor.run { state.loading = false; state.error = error.localizedDescription; self.browseStates[mode] = state } }
        }
    }
    
    func selectBrowseFilter(_ mode: BrowseMode, filterName: String, option: BrowseOption) {
        guard var state = browseStates[mode] else { return }
        var filters = state.filters
        // Clear subsequent filters
        if let catalog = state.catalog {
            let idx = catalog.filters.firstIndex { $0.name == filterName } ?? 0
            for later in catalog.filters.dropFirst(idx + 1) { filters.removeValue(forKey: later.name) }
        }
        if option.value.isEmpty { filters.removeValue(forKey: filterName) } else { filters[filterName] = option.value }
        state.filters = filters
        state.target = nil
        state.catalog = nil
        browseStates[mode] = state
        loadBrowseCatalog(mode)
    }
    
    func selectBrowseTarget(_ mode: BrowseMode, option: BrowseOption) {
        guard var state = browseStates[mode] else { return }
        state.target = BrowseTarget(mode: mode, option: option, filters: state.filters)
        browseStates[mode] = state
        loadBrowseWeek(mode)
    }
    
    func loadBrowseWeek(_ mode: BrowseMode) {
        guard let state = browseStates[mode], let target = state.target else { return }
        let key = browseCacheKey(for: target, date: selectedDate)
        guard !browsePending.contains(key) else { return }
        if let cached = loadBrowseWeekFromCache(target, date: selectedDate) { snapshot = cached }
        browsePending.insert(key); browseErrors.removeValue(forKey: key)
        Task {
            do { let snap = try await scheduleService.refreshBrowseWeek(target: target, date: selectedDate); await MainActor.run { self.browsePending.remove(key); self.cacheService.save(snap, forKey: key); if self.browseStates[mode]?.target == target && self.browseCacheKey(for: target, date: self.selectedDate) == key { self.snapshot = snap } } }
            catch { await MainActor.run { self.browsePending.remove(key); self.browseErrors[key] = error.localizedDescription } }
        }
    }
    
    func openTerminal() { guard theme == .shhware else { return }; showTerminal = true }
    func closeTerminal() { showTerminal = false }
    
    // MARK: - Helpers
    
    private func cacheKey(for settings: Settings, week: Date) -> String {
        let prefix = settings.isSheets ? "v4:sheets" : "v3:\(settings.faculty)"
        return "\(prefix):\(settings.group):\(ScheduleService.dateFormatter.string(from: week))"
    }
    func browseCacheKey(for target: BrowseTarget, date: Date) -> String {
        "browse:\(target.mode.rawValue):\(target.option.value):\(ScheduleService.dateFormatter.string(from: ScheduleService.monday(date)))"
    }
    private func loadBrowseWeekFromCache(_ target: BrowseTarget, date: Date) -> Snapshot? { cacheService.loadSnapshot(forKey: browseCacheKey(for: target, date: date)) }
    private func formattedDate(_ date: Date) -> String { let f = DateFormatter(); f.locale = language.locale; f.dateFormat = "EEE, dd MMM"; f.timeZone = TimeZone(identifier: "Europe/Moscow"); return f.string(from: date).uppercased() }
    
    private func startPeriodicRefresh() {
        Timer.publish(every: 3600, on: .main, in: .common).autoconnect().sink { [weak self] _ in Task { @MainActor in self?.refreshSchedule(); CacheService.shared.pruneCache(currentWeek: Date()) } }.store(in: &cancellables)
    }
}
