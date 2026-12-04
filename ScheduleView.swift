import SwiftUI

struct ScheduleView: View {
    @EnvironmentObject var viewModel: ScheduleViewModel
    @State private var showSettings = false
    @State private var scrollPosition: CGFloat = 0
    @State private var showBrowsePicker = false
    @State private var browsePickerMode: BrowseMode?
    @State private var browsePickerFilter: BrowseFilter?
    @State private var browsePickerOptions: [BrowseOption] = []
    @State private var browsePickerTitle = ""
    @State private var browseSearchText = ""
    
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                viewModel.theme.background.ignoresSafeArea()
                if viewModel.theme == .vikusya { VikusyaBackground().ignoresSafeArea() }
                
                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 0) {
                            headerView.id("top")
                            if viewModel.settings.university == "rsreu" { browseTabsView }
                            if let mode = viewModel.browseMode { BrowseCatalogView(mode: mode, onFilterTap: { filter, options in openBrowsePicker(for: filter, options: options, mode: mode) }, onTargetTap: { viewModel.selectBrowseTarget(mode, option: $0) }).frame(height: 260) }
                            weekSelectorView
                            daySelectorView
                            Divider().background(viewModel.theme.border).padding(.vertical, 8)
                            dayHeaderView
                            lessonsView
                            actionsView
                            bottomDecorationView
                        }
                        .padding(.horizontal, 16).padding(.top, 2).padding(.bottom, 24)
                        .background(GeometryReader { g in Color.clear.preference(key: ScrollOffsetPreferenceKey.self, value: g.frame(in: .named("scroll")).minY) })
                    }
                    .coordinateSpace(name: "scroll")
                    .onPreferenceChange(ScrollOffsetPreferenceKey.self) { viewModel.scheduleScrollPosition = -$0 }
                }
                
                if viewModel.showTerminal { TerminalView(font: viewModel.font, onExit: { viewModel.closeTerminal() }).transition(.move(edge: .bottom).combined(with: .opacity)).zIndex(1) }
                if showSettings { SettingsView(viewModel: viewModel, onDismiss: { showSettings = false }).transition(.move(edge: .trailing).combined(with: .opacity)).zIndex(2) }
                if showBrowsePicker { browsePickerOverlay.zIndex(3) }
            }
            .animation(.easeInOut(duration: 0.2), value: viewModel.showTerminal)
            .animation(.easeInOut(duration: 0.2), value: showSettings)
            .animation(.easeInOut(duration: 0.2), value: showBrowsePicker)
            .preferredColorScheme(viewModel.theme.statusBarStyle)
        }
        .onAppear { viewModel.loadSnapshot() }
    }
    
    // MARK: Header
    private var headerView: some View {
        HStack {
            Button(action: { showSettings = true }) { Image(systemName: "gearshape.fill").font(.system(size: 24, weight: .medium)).foregroundStyle(viewModel.theme.primary).frame(width: 48, height: 48).contentShape(Rectangle()) }.accessibilityLabel(viewModel.language == .russian ? "Настройки" : "Settings")
            Spacer()
            if viewModel.theme == .shhware { Image(systemName: "calendar").resizable().scaledToFit().frame(width: 48, height: 48).padding(12).onTapGesture { if let u = URL(string: "https://shhware.org") { UIApplication.shared.open(u) } }.accessibilityLabel("Shhware") }
        }.frame(height: 48)
    }
    
    // MARK: Browse Tabs
    private var browseTabsView: some View {
        HStack(spacing: 0) {
            BrowseTabButton(label: viewModel.language == .russian ? "группы" : "groups", isActive: viewModel.browseMode == nil) { viewModel.switchBrowseMode(nil) }
            BrowseTabButton(label: viewModel.language == .russian ? "преподаватели" : "teachers", isActive: viewModel.browseMode == .teacher) { viewModel.switchBrowseMode(.teacher) }
            BrowseTabButton(label: viewModel.language == .russian ? "аудитории" : "rooms", isActive: viewModel.browseMode == .room) { viewModel.switchBrowseMode(.room) }
        }.padding(.bottom, 8)
    }
    
    // MARK: Week Selector
    private var weekSelectorView: some View {
        let week = ScheduleService.monday(viewModel.selectedDate)
        let isCurrent = Calendar.current.isDate(week, equalTo: ScheduleService.monday(Date()), toGranularity: .weekOfYear)
        let f = DateFormatter(); f.locale = viewModel.language.locale; f.dateFormat = "dd MMM"; f.timeZone = TimeZone(identifier: "Europe/Moscow")
        let label = "\(f.string(from: week)) - \(f.string(from: Calendar.current.date(byAdding: .day, value: 6, to: week)!))"
        let display = isCurrent ? "\(label)\n(\(viewModel.language == .russian ? "текущая неделя" : "current week"))" : label
        return HStack {
            Button(action: { viewModel.changeDate(Calendar.current.date(byAdding: .weekOfYear, value: -1, to: viewModel.selectedDate)!) }) { Text("[ < ]").font(viewModel.font.font(size: 13)).foregroundStyle(viewModel.theme.primary).frame(minHeight: 48).padding(.horizontal, 8) }
            Text(display).font(viewModel.font.font(size: 12)).foregroundStyle(isCurrent ? viewModel.theme.primary : viewModel.theme.muted).multilineTextAlignment(.center).frame(maxWidth: .infinity)
            Button(action: { viewModel.changeDate(Calendar.current.date(byAdding: .weekOfYear, value: 1, to: viewModel.selectedDate)!) }) { Text("[ > ]").font(viewModel.font.font(size: 13)).foregroundStyle(viewModel.theme.primary).frame(minHeight: 48).padding(.horizontal, 8) }
        }
    }
    
    // MARK: Day Selector
    private var daySelectorView: some View {
        let week = ScheduleService.monday(viewModel.selectedDate)
        let f = DateFormatter(); f.locale = viewModel.language.locale; f.dateFormat = "EEE"; f.timeZone = TimeZone(identifier: "Europe/Moscow")
        return HStack(spacing: 0) {
            ForEach(0..<7) { i in
                let date = Calendar.current.date(byAdding: .day, value: i, to: week)!
                let sel = Calendar.current.isDate(date, inSameDayAs: viewModel.selectedDate)
                let label = f.string(from: date).uppercased()
                Button(action: { viewModel.changeDate(date) }) { VStack(spacing: 1) { Text(label); Text("\(Calendar.current.component(.day, from: date))") }.font(viewModel.font.font(size: 11)).foregroundStyle(sel ? (viewModel.theme == .shhware ? .black : viewModel.theme.onSelected) : viewModel.theme.primary).frame(maxWidth: .infinity, minHeight: 38).background(sel ? viewModel.theme.selected : Color.clear).padding(1) }.buttonStyle(.plain)
            }
        }.background(viewModel.theme.border.opacity(0.5)).clipShape(RoundedRectangle(cornerRadius: 4))
    }
    
    // MARK: Day Header
    private var dayHeaderView: some View {
        HStack {
            Text(viewModel.selectedDate.formatted(date: .complete, time: .omitted)).font(viewModel.font.font(size: 13)).foregroundStyle(viewModel.theme.muted)
            Spacer()
            let count = viewModel.dayLessons?.count ?? 0
            let txt = viewModel.dayLessons == nil ? (viewModel.language == .russian ? "НЕТ ДАННЫХ" : "NO DATA") : "\(viewModel.language == .russian ? "пар" : "classes"): \(count)"
            Text(txt).font(viewModel.font.font(size: 12)).foregroundStyle(viewModel.theme.muted)
        }
    }
    
    // MARK: Lessons
    private var lessonsView: some View {
        VStack(spacing: 0) {
            if let mode = viewModel.browseMode, viewModel.browseStates[mode]?.target == nil {
                Text(viewModel.language == .russian ? "Выберите объект выше." : "Choose an item above.").font(viewModel.font.font(size: 15)).foregroundStyle(viewModel.theme.muted).frame(maxWidth: .infinity, minHeight: 100)
            } else if viewModel.dayLessons == nil || viewModel.dayLessons?.isEmpty == true {
                let txt = viewModel.dayLessons == nil ? (viewModel.language == .russian ? "Расписание не загружено." : "No schedule loaded.") : (viewModel.language == .russian ? "Нет пар." : "No classes.")
                Text(txt).font(viewModel.font.font(size: 16)).foregroundStyle(viewModel.theme.primary).frame(maxWidth: .infinity, minHeight: 100).padding(.vertical, 24)
            } else if let lessons = viewModel.dayLessons {
                ForEach(Array(lessons.enumerated()), id: \.element.id) { idx, lesson in
                    LessonRowView(lesson: lesson, index: idx, selectedDate: viewModel.selectedDate, showTeachers: viewModel.showTeachers || viewModel.browseMode != nil, theme: viewModel.theme, font: viewModel.font, language: viewModel.language)
                    Divider().background(viewModel.theme.border)
                }
            }
            
            // Browse status
            if let mode = viewModel.browseMode, let target = viewModel.browseStates[mode]?.target {
                let key = viewModel.browseCacheKey(for: target, date: viewModel.selectedDate)
                let status: String
                if viewModel.browsePending.contains(key) { status = viewModel.language == .russian ? "загрузка…" : "loading…" }
                else if let err = viewModel.browseErrors[key] { status = "\(viewModel.language == .russian ? "ошибка загрузки: " : "load failed: ")\(err)\(viewModel.dayLessons != nil ? (viewModel.language == .russian ? " / кеш" : " / cache") : "")" }
                else if let snap = viewModel.snapshot { status = snap.status }
                else { status = "" }
                if !status.isEmpty { Text(status).font(viewModel.font.font(size: 12)).foregroundStyle(viewModel.theme.muted).padding(.top, 8) }
                
                // Room mode current/next
                if mode == .room, let lessons = viewModel.dayLessons, Calendar.current.isDate(viewModel.selectedDate, inSameDayAs: Date()) {
                    let now = ScheduleService.moscowTime()
                    let active = lessons.filter { les in guard let iv = les.timeInterval, let s = ScheduleService.timeFormatter.date(from: iv.start), let e = ScheduleService.timeFormatter.date(from: iv.end) else { return false }; return now >= s && now < e }
                    let next = lessons.filter { les in guard let iv = les.timeInterval, let s = ScheduleService.timeFormatter.date(from: iv.start) else { return false }; return s > now }.min { a, b in guard let as_ = a.timeInterval.flatMap({ ScheduleService.timeFormatter.date(from: $0.start) }), let bs = b.timeInterval.flatMap({ ScheduleService.timeFormatter.date(from: $0.start) }) else { return false }; return as_ < bs }
                    var txt: String
                    if !active.isEmpty { let le = active.compactMap { $0.timeInterval?.end }.compactMap { ScheduleService.timeFormatter.date(from: $0) }.max()!; txt = "\(viewModel.language == .russian ? "Занятие по расписанию до " : "Scheduled class until ")\(ScheduleService.timeFormatter.string(from: le))" }
                    else { txt = viewModel.language == .russian ? "Сейчас нет занятий по расписанию" : "No scheduled class now"; if let n = next, let ns = n.timeInterval?.start { txt += " / \(viewModel.language == .russian ? "следующее" : "next"): \(ns)" } }
                    Text(txt).font(viewModel.font.font(size: 12)).foregroundStyle(viewModel.theme.muted).padding(.top, 4)
                }
            }
        }
    }
    
    // MARK: Actions
    private var actionsView: some View {
        HStack(spacing: 0) {
            ActionButton(label: viewModel.language == .russian ? "[ обновить ]" : "[ refresh ]") {
                if viewModel.browseMode == nil { viewModel.refreshSchedule() }
                else if viewModel.browseStates[viewModel.browseMode!]?.target == nil { viewModel.loadBrowseCatalog(viewModel.browseMode!) }
                else { viewModel.loadBrowseWeek(viewModel.browseMode!) }
            }
            ActionButton(label: viewModel.language == .russian ? "[ сегодня ]" : "[ today ]") { viewModel.changeDate(Date()) }
            ActionButton(label: viewModel.language == .russian ? "[ источник ]" : "[ source ]") { openSourceURL() }
        }.padding(.top, 16)
    }
    private func openSourceURL() {
        var urlStr: String
        if let mode = viewModel.browseMode, let target = viewModel.browseStates[mode]?.target { urlStr = "https://rasp.rsreu.ru/schedule-frame/group?faculty=\(target.filters["faculty"] ?? "")&group=\(target.option.value)&date=\(ScheduleService.dateFormatter.string(from: ScheduleService.monday(viewModel.selectedDate)))" }
        else if let mode = viewModel.browseMode, let state = viewModel.browseStates[mode] { urlStr = "https://rasp.rsreu.ru/schedule-frame/group?faculty=\(state.filters["faculty"] ?? "")" }
        else { urlStr = ScheduleService.shared.officialURL(for: viewModel.settings, date: viewModel.selectedDate) }
        if let u = URL(string: urlStr) { UIApplication.shared.open(u) }
    }
    
    @ViewBuilder private var bottomDecorationView: some View {
        if viewModel.theme == .vikusya { PawButton(action: {}).frame(width: 100, height: 100).frame(maxWidth: .infinity).padding(.top, 16) }
        else { Button(action: { viewModel.openTerminal() }) { Text(">_").font(viewModel.font.font(size: 32)).foregroundStyle(viewModel.theme.primary).frame(width: 100, height: 80) }.buttonStyle(.plain).frame(maxWidth: .infinity).padding(.top, 16) }
    }
    
    // MARK: Browse Picker Overlay
    private var browsePickerOverlay: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea().onTapGesture { closeBrowsePicker() }
            VStack(spacing: 0) {
                HStack {
                    Text(browsePickerTitle).font(viewModel.font.font(size: 15)).foregroundStyle(viewModel.theme.primary)
                    Spacer()
                    Button(action: closeBrowsePicker) { Text("×").font(.system(size: 25)).foregroundStyle(viewModel.theme.primary) }
                }.padding(.horizontal, 12).padding(.vertical, 8).background(viewModel.theme.surface)
                
                TextField(viewModel.language == .russian ? "Поиск" : "Search", text: $browseSearchText)
                    .font(viewModel.font.font(size: 14)).foregroundStyle(viewModel.theme.primary)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(viewModel.theme.surface)
                
                let filtered = browsePickerOptions.filter { opt in
                    browseSearchText.split(separator: " ").allSatisfy { opt.label.localizedCaseInsensitiveContains(String($0)) }
                }
                
                List(filtered) { opt in
                    Button(action: { selectBrowseOption(opt) }) {
                        Text(opt.label).font(viewModel.font.font(size: 14)).foregroundStyle(viewModel.theme.primary).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8).padding(.horizontal, 12)
                    }.listRowBackground(viewModel.theme.surface)
                }
                .listStyle(.plain)
                .frame(maxHeight: min(280, CGFloat(filtered.count) * 44 + 60))
                .background(viewModel.theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .padding(12)
            }
            .background(viewModel.theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 16)
            .shadow(radius: 20)
        }
        .transition(.opacity.combined(with: .scale))
    }
    
    private func openBrowsePicker(for filter: BrowseFilter, options: [BrowseOption], mode: BrowseMode) {
        browsePickerFilter = filter
        browsePickerMode = mode
        browsePickerOptions = [BrowseOption(value: "", label: viewModel.language == .russian ? "Все" : "All")] + options
        browsePickerTitle = filter.label
        browseSearchText = ""
        showBrowsePicker = true
    }
    
    private func closeBrowsePicker() { showBrowsePicker = false; browsePickerFilter = nil; browsePickerMode = nil }
    
    private func selectBrowseOption(_ option: BrowseOption) {
        guard let mode = browsePickerMode, let filter = browsePickerFilter else { return }
        viewModel.selectBrowseFilter(mode, filterName: filter.name, option: option)
        closeBrowsePicker()
    }
}

// MARK: - Supporting Views
struct BrowseTabButton: View { let label: String; let isActive: Bool; let action: () -> Void; @Environment(\.theme) var theme; @Environment(\.appFont) var font; var body: some View { Button(action: action) { Text(label).font(font.font(size: 12)).foregroundStyle(isActive ? theme.onSelected : theme.primary).frame(maxWidth: .infinity, minHeight: 32).padding(.horizontal, 8).background(isActive ? theme.selected : Color.clear) }.buttonStyle(.plain) } }
struct ActionButton: View { let label: String; let action: () -> Void; @Environment(\.theme) var theme; @Environment(\.appFont) var font; var body: some View { Button(action: action) { Text(label).font(font.font(size: 13)).foregroundStyle(theme.primary).frame(maxWidth: .infinity, minHeight: 44) }.buttonStyle(.plain) } }
struct LessonRowView: View {
    let lesson: Lesson; let index: Int; let selectedDate: Date; let showTeachers: Bool; let theme: ScheduleTheme; let font: AppFont; let language: AppLanguage
    private var isFinished: Bool { selectedDate < Calendar.current.startOfDay(for: Date()) || (Calendar.current.isDate(selectedDate, inSameDayAs: Date()) && lesson.timeInterval.map { ScheduleService.timeFormatter.date(from: $0.end)! <= ScheduleService.moscowTime() } ?? false) }
    private var isCurrent: Bool { Calendar.current.isDate(selectedDate, inSameDayAs: Date()) && lesson.timeInterval.map { iv in guard let s = ScheduleService.timeFormatter.date(from: iv.start), let e = ScheduleService.timeFormatter.date(from: iv.end) else { return false }; let now = ScheduleService.moscowTime(); return now >= s && now < e } ?? false }
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) { Text(isCurrent ? ">" : (isFinished ? "x" : " ")).foregroundStyle(isCurrent ? theme.primary : theme.muted); Text(String(format: "%02d", index + 1)).foregroundStyle(theme.muted); Text("/").foregroundStyle(theme.muted); Text(lesson.time).foregroundStyle(isCurrent ? theme.primary : theme.muted) }.font(font.font(size: 12))
            Text(lesson.title.isEmpty ? (language == .russian ? "Проверьте изменения" : "Check changes") : lesson.title).font(font.font(size: 17, weight: isCurrent ? .bold : .regular)).foregroundStyle(isFinished ? theme.muted : theme.primary).strikethrough(isFinished)
            let det = [lesson.displayType, lesson.rooms].filter { !$0.isEmpty }.joined(separator: " / "); if !det.isEmpty { Text(det).font(font.font(size: 13)).foregroundStyle(theme.muted) }
            if showTeachers && !lesson.teachers.isEmpty { Text(lesson.teachers).font(font.font(size: 12)).foregroundStyle(theme.muted) }
            if !lesson.groups.isEmpty { Text("\(language == .russian ? "Группы" : "Groups"): \(lesson.groups)").font(font.font(size: 12)).foregroundStyle(theme.muted) }
            if !lesson.note.isEmpty { NoteView(note: lesson.note, theme: theme, font: font, language: language) }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
    }
}
struct NoteView: View { let note: String; let theme: ScheduleTheme; let font: AppFont; let language: AppLanguage; var body: some View { let label = "\(language == .russian ? "примечание" : "source note"): \(note)"; Text(label).font(font.font(size: 12)).foregroundStyle(theme.muted).environment(\.openURL, OpenURLAction { u in UIApplication.shared.open(u); return .handled }) } }
struct PawButton: View { let action: () -> Void; @Environment(\.theme) var theme; var body: some View { Button(action: action) { Image(systemName: "pawprint.fill").resizable().scaledToFit().frame(width: 100, height: 100).padding(14) }.buttonStyle(.plain).accessibilityLabel("Paw") } }

struct ThemeKey: EnvironmentKey { static let defaultValue: ScheduleTheme = .shhware }
struct FontKey: EnvironmentKey { static let defaultValue: AppFont = .system }
extension EnvironmentValues { var theme: ScheduleTheme { get { self[ThemeKey.self] } set { self[ThemeKey.self] = newValue } }; var appFont: AppFont { get { self[FontKey.self] } set { self[FontKey.self] = newValue } } }
struct ScrollOffsetPreferenceKey: PreferenceKey { static var defaultValue: CGFloat = 0; static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() } }
