import ScheduleCore
import SwiftUI
import WidgetKit

struct ScheduleScreen: View {
    private struct Request: Equatable {
        let selection: ScheduleSelection
        let monday: Date
        let revision: Int
    }

    let source: any ScheduleSource
    let cache: ScheduleCache
    @AppStorage("homeGroup") private var homeGroup = Data()
    @AppStorage("scheduleTheme") private var themeName = ScheduleTheme.Preset.shhware.rawValue
    @AppStorage("scheduleThemeSurface") private var themeSurface = ThemeSurface.ink.rawValue
    @AppStorage("scheduleThemeHighlight") private var themeHighlight = ThemeHighlight.lavender.rawValue
    @State private var showTheme = false
    @AppStorage("classReminderMinutes") private var classLead = 0
    @AppStorage("taskRemindersEnabled") private var taskReminders = false
    @AppStorage("classReminderTimetable.v1") private var reminderTimetable = Data()
    @AppStorage("personalTasks.v1") private var reminderTasks = Data()
    @State private var browseMode: ScheduleMode?
    @State private var showCustomSource = false
    @State private var showTasks = false
    @State private var showContacts = false
    @State private var showReminders = false
    @State private var taskDraft: PersonalTask?
    @State private var selection: ScheduleSelection?
    @State private var date: Date
    @State private var loadedWeek: (request: Request, value: ScheduleWeek)?
    @State private var error: String?
    @State private var loading = false
    @State private var fromCache = false
    @State private var revision = 0
    @State private var showDatePicker = false

    init(source: any ScheduleSource, date: Date = Date(), cache: ScheduleCache = .shared) {
        self.source = source
        self.cache = cache
        _date = State(initialValue: date)
    }

    private var week: ScheduleWeek? {
        guard let loadedWeek, let request,
              loadedWeek.request.selection == request.selection, loadedWeek.request.monday == request.monday
        else { return nil }
        return loadedWeek.value
    }

    private var theme: ScheduleTheme {
        ScheduleTheme(preset: ScheduleTheme.Preset(rawValue: themeName) ?? .shhware,
                      surface: ThemeSurface(rawValue: themeSurface) ?? .ink,
                      highlight: ThemeHighlight(rawValue: themeHighlight) ?? .lavender)
    }
    private var monday: Date { UniversityCalendar.monday(containing: date) }
    private var home: ScheduleSelection? { try? JSONDecoder().decode(ScheduleSelection.self, from: homeGroup) }
    private var request: Request? {
        (selection ?? home).map { Request(selection: $0, monday: monday, revision: revision) }
    }
    private var lessons: [Lesson] { week?.days[UniversityCalendar.dayIndex(date)] ?? [] }

    private var reminderInputs: ReminderInputs {
        ReminderInputs(classLead: classLead, taskReminders: taskReminders,
                       timetable: reminderTimetable, tasks: reminderTasks)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if theme.preset == .shhware {
                ShhwareCat().frame(height: 52)
            }
            rule
            if let request {
                weekControls(request)
                rule
                ScrollView {
                    dayContents
                        .padding(.vertical, 12)
                }
                bottomBar(request)
            } else {
                Spacer()
                VStack(spacing: 16) {
                    Text("Выберите группу РГРТУ")
                        .font(.headline)
                    Button("[ Выбрать группу ]") { browseMode = .group }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("choose-group")
                }
                Spacer()
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.background.ignoresSafeArea())
        .foregroundStyle(theme.foreground)
        .tint(theme.accent)
        .font(.system(.body, design: theme.fontDesign))
        .preferredColorScheme(theme.isDark ? .dark : .light)
        .sheet(item: $browseMode) { mode in
            CatalogScreen(mode: mode, source: activeSource(for: mode)) { selected in
                apply(selected)
            }
        }
        .sheet(isPresented: $showTheme) {
            ThemeSettings(theme: theme) { updated in
                themeName = updated.preset.rawValue
                themeSurface = updated.surface.rawValue
                themeHighlight = updated.highlight.rawValue
            }
        }
        .onChange(of: theme, initial: true) { _, value in
            #if DEBUG
            if FixtureTransport.source != nil { return }
            #endif
            if WidgetStore.recordTheme(value) { WidgetCenter.shared.reloadAllTimelines() }
        }
        .sheet(isPresented: $showReminders) {
            ReminderSettings()
        }
        .sheet(isPresented: $showContacts) {
            UniversityContactsScreen()
        }
        .sheet(isPresented: $showTasks) {
            TaskScreen(date: date, initialDraft: taskDraft)
        }
        .sheet(isPresented: $showCustomSource) {
            CustomSourceScreen(existing: home?.mode == .custom ? home : nil, onSelect: apply)
        }
        .sheet(isPresented: $showDatePicker) {
            NavigationStack {
                DatePicker("Дата", selection: $date, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .padding()
                    .environment(\.calendar, UniversityCalendar.calendar)
                    .environment(\.timeZone, UniversityCalendar.calendar.timeZone)
                    .environment(\.locale, Locale(identifier: "ru_RU"))
                    .navigationTitle("Перейти к дате")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Готово") { showDatePicker = false }
                        }
                    }
            }
            .presentationDetents([.medium, .large])
        }
        .task(id: reminderInputs) {
            #if DEBUG
            if FixtureTransport.source != nil { return }
            #endif
            await LocalReminders.shared.refresh(reminderInputs)
        }
        .task(id: request) {
            await load(request)
        }
    }

    private var rule: some View {
        Rectangle().fill(theme.border).frame(height: 1).accessibilityHidden(true)
    }

    private var header: some View {
        ZStack {
            Text(request?.selection.mode.russianTitle ?? "Расписание")
                .font(.system(.headline, design: theme.fontDesign))
                .accessibilityAddTraits(.isHeader)
            HStack {
                Menu {
                    if home != nil {
                        Button("Моя группа", systemImage: "house") { selection = nil }
                    }
                    ForEach(ScheduleMode.allCases.filter { $0 != .custom }) { mode in
                        Button(mode.russianTitle) { browseMode = mode }
                    }
                    Button("Свой источник JSON") { showCustomSource = true }
                    Button("Контакты РГРТУ", systemImage: "phone") { showContacts = true }
                    Button("Напоминания", systemImage: "bell") { showReminders = true }
                    if !lessons.isEmpty {
                        ShareLink(item: CalendarDocument(data: CalendarExport.day(date, lessons: lessons)),
                                  preview: SharePreview("Расписание Shhdule")) {
                            Label("Экспорт дня в календарь", systemImage: "calendar.badge.plus")
                        }
                    }
                    Button("Тема и виджеты", systemImage: "paintpalette") { showTheme = true }
                } label: {
                    Image(systemName: "line.3.horizontal")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Меню")
                Spacer()
                Button {
                    taskDraft = nil
                    showTasks = true
                } label: {
                    Image(systemName: "checklist")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Задания")
                .accessibilityIdentifier("open-tasks")
                if theme.preset == .shhware {
                    Image("ShhMark")
                        .resizable()
                        .interpolation(.none)
                        .frame(width: 24, height: 24)
                        .padding(.trailing, 10)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(minHeight: 48)
    }

    private func weekControls(_ request: Request) -> some View {
        VStack(spacing: 10) {
            HStack {
                Text(request.selection.option.label).font(.headline)
                Spacer()
                Text(parity).font(.caption).foregroundStyle(theme.muted)
            }
            HStack {
                Button {
                    date = UniversityCalendar.addDays(-7, to: date)
                } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                    .accessibilityLabel("Предыдущая неделя")
                Spacer()
                Button {
                    showDatePicker = true
                } label: {
                    VStack(spacing: 2) {
                        Text("\(formatted(monday, "d MMM")) – \(formatted(UniversityCalendar.addDays(6, to: monday), "d MMM"))")
                        if monday == UniversityCalendar.monday(containing: Date()) {
                            Text("Текущая неделя").foregroundStyle(theme.muted)
                        }
                    }
                }
                .accessibilityLabel("Выбрать дату")
                Spacer()
                Button {
                    date = UniversityCalendar.addDays(7, to: date)
                } label: {
                    Image(systemName: "chevron.right").frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                    .accessibilityLabel("Следующая неделя")
            }
            .font(.footnote)
            .frame(minHeight: 44)
            HStack(spacing: 2) {
                ForEach(0..<7) { index in
                    let day = UniversityCalendar.addDays(index, to: monday)
                    let selected = UniversityCalendar.dayIndex(date) == index
                    Button { date = day } label: {
                        VStack(spacing: 2) {
                            Image(systemName: "triangle.fill")
                                .rotationEffect(.degrees(180))
                                .font(.system(size: 6))
                                .opacity(selected ? 1 : 0)
                                .accessibilityHidden(true)
                            Text(formatted(day, "EEE"))
                            Text(formatted(day, "d")).monospacedDigit()
                        }
                        .fontWeight(selected ? .bold : .regular)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(selected ? theme.selectedText : theme.muted)
                        .background(selected ? theme.selected : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                    }
                    .font(.caption)
                    .buttonStyle(.plain)
                    .accessibilityLabel(formatted(day, "EEEE, d MMMM"))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .padding(.vertical, 12)
    }

    private var parity: String {
        switch week?.parity {
        case "NUMERATOR": return "Числитель"
        case "DENOMINATOR": return "Знаменатель"
        default: return ""
        }
    }

    @ViewBuilder private var dayContents: some View {
        LazyVStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(formatted(date, "yyyy-MM-dd"))
                Spacer()
                if week != nil { Text("Занятий: \(lessons.count)") }
            }
            .font(.caption)
            .foregroundStyle(theme.muted)
            if loading {
                ProgressView("Обновление…")
                    .font(.caption)
            }
            if let error {
                Text(error).font(.footnote).foregroundStyle(theme.accent)
            }
            if fromCache {
                Label("Сохранённое расписание", systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(theme.muted)
            }
            if week != nil && lessons.isEmpty {
                Text("Нет занятий").padding(.vertical, 14)
            }
            if !lessons.isEmpty {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    if let status = dayStatus(now: context.date) {
                        Text(status).font(.caption).foregroundStyle(theme.accent)
                    }
                }
            }
            ForEach(lessons.indices, id: \.self) { index in
                let lesson = lessons[index]
                if index > 0, let previous = LessonTime(lessons[index - 1].time),
                   let current = LessonTime(lesson.time), current.startMinute > previous.endMinute {
                    Text("Перерыв: \(current.startMinute - previous.endMinute) мин")
                        .font(.caption)
                        .foregroundStyle(theme.muted)
                }
                lessonRow(lesson)
                rule
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func dayStatus(now: Date) -> String? {
        guard UniversityCalendar.calendar.isDate(now, inSameDayAs: date) else { return nil }
        let intervals = lessons.compactMap { LessonTime($0.time)?.interval(on: date) }
        if let current = intervals.first(where: { $0.start <= now && now < $0.end }) {
            return "До конца пары: \(minutes(from: now, to: current.end)) мин"
        }
        if let next = intervals.filter({ $0.start > now }).min(by: { $0.start < $1.start }) {
            return "До следующей пары: \(minutes(from: now, to: next.start)) мин"
        }
        return nil
    }

    private func minutes(from start: Date, to end: Date) -> Int {
        Int(ceil(end.timeIntervalSince(start) / 60))
    }

    private func lessonRow(_ lesson: Lesson) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            let number = week?.bellTimes(for: UniversityCalendar.dayIndex(date)).firstIndex(of: lesson.time).map { String(format: "%02d / ", $0 + 1) } ?? ""
            Text(number + lesson.time).font(.caption).foregroundStyle(theme.muted)
            Text(lesson.title).font(.system(.body, design: theme.fontDesign))
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if !lesson.type.isEmpty {
                    Text(lessonType(lesson.type)).foregroundStyle(theme.lessonColor(lesson.type))
                }
                if !lesson.rooms.isEmpty {
                    related(lesson.rooms, links: lesson.roomLinks, mode: .classroom)
                }
            }
            .font(.subheadline)
            if !lesson.teachers.isEmpty {
                related(lesson.teachers, links: lesson.teacherLinks, mode: .lecturer)
                    .font(.footnote)
            }
            if let note = lesson.note, !note.isEmpty {
                Text(note).font(.footnote).foregroundStyle(theme.muted)
            }
            if !lesson.groups.isEmpty {
                Text(lesson.groups).font(.footnote).foregroundStyle(theme.muted)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .contextMenu {
            Button("Добавить задание к паре", systemImage: "plus") {
                let start = LessonTime(lesson.time)?.interval(on: date).start
                taskDraft = PersonalTask(date: start ?? date, timed: start != nil, lesson: lesson.title)
                showTasks = true
            }
        }
    }

    @ViewBuilder private func related(_ label: String, links: [ScheduleOption], mode: ScheduleMode) -> some View {
        if links.isEmpty {
            Text(label).foregroundStyle(theme.muted)
        } else {
            Menu {
                ForEach(links) { option in
                    Button(option.label) {
                        selection = ScheduleSelection(mode: mode, filters: [:], option: option)
                    }
                }
            } label: {
                Text(label).underline().foregroundStyle(theme.muted)
            }
        }
    }

    private func bottomBar(_ request: Request) -> some View {
        HStack {
            Button("[ Обновить ]") { revision += 1 }.accessibilityIdentifier("refresh-schedule")
            Spacer(minLength: 4)
            Button("[ Сегодня ]") { date = Date() }
            Spacer(minLength: 4)
            if let url = activeSource(for: request.selection.mode).url(for: request.selection, monday: request.monday) {
                Link("[ Источник ]", destination: url)
            }
        }
        .font(.caption)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(minHeight: 48)
    }

    private func activeSource(for mode: ScheduleMode) -> any ScheduleSource {
        switch mode {
        case .custom: return CustomScheduleSource()
        case .polytech: return PolytechScheduleSource()
        default: return source
        }
    }

    private func apply(_ selected: ScheduleSelection) {
        if selected.mode == .group || selected.mode == .custom || selected.mode == .polytech {
            if selected != home {
                reminderTimetable = Data()
                if WidgetStore.clear() {
                    WidgetCenter.shared.reloadAllTimelines()
                }
            }
            homeGroup = (try? JSONEncoder().encode(selected)) ?? homeGroup
            selection = nil
        } else {
            selection = selected
        }
    }

    private func formatted(_ date: Date, _ style: String) -> String {
        UniversityCalendar.format(date, as: style, locale: "ru_RU")
    }

    private func lessonType(_ type: String) -> String {
        ["LECTURE": "Лекция", "PRACTICE": "Практика", "LAB": "Лабораторная"][type] ?? type
    }

    private func updateWidgets(for request: Request, week: ScheduleWeek, isFallback: Bool = false) {
        guard request.selection == home else { return }
        #if DEBUG
        if FixtureTransport.source != nil { return }
        #endif
        let previous = try? JSONDecoder().decode(WidgetSchedule.self, from: reminderTimetable)
        var timetable = previous ?? WidgetSchedule(label: request.selection.option.label)
        timetable.record(week, monday: request.monday, isFallback: isFallback)
        if timetable != previous, let encoded = try? JSONEncoder().encode(timetable) {
            reminderTimetable = encoded
        }
        if WidgetStore.record(week, label: request.selection.option.label, monday: request.monday, isFallback: isFallback) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    @MainActor private func load(_ pending: Request?) async {
        guard let pending else { return }
        guard !Task.isCancelled, request == pending else { return }
        loading = true
        error = nil
        // Keep a currently visible week while refreshing even if writing the disk cache failed.
        fromCache = week != nil
        if let saved = await cache.snapshot(for: pending.selection, monday: pending.monday),
           !Task.isCancelled, request == pending, week == nil {
            loadedWeek = (pending, saved.week)
            fromCache = true
            updateWidgets(for: pending, week: saved.week, isFallback: true)
        }
        defer {
            if !Task.isCancelled, request == pending { loading = false }
        }
        do {
            try Task.checkCancellation()
            let incoming = try await activeSource(for: pending.selection.mode).week(for: pending.selection, monday: pending.monday)
            guard !Task.isCancelled, request == pending else { return }
            loadedWeek = (pending, incoming)
            fromCache = false
            updateWidgets(for: pending, week: incoming)
            try? await cache.store(incoming, for: pending.selection, monday: pending.monday)
        } catch {
            guard !Task.isCancelled, request == pending else { return }
            self.error = ScheduleError.displayMessage(for: error)
        }
    }
}
