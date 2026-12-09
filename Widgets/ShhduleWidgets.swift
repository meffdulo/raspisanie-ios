import ScheduleCore
import SwiftUI
import WidgetKit

private struct ScheduleEntry: TimelineEntry {
    let date: Date
    let schedule: WidgetSchedule?
    var theme = ScheduleTheme()
    var placeholder = false
}

private struct ScheduleProvider: TimelineProvider {
    func placeholder(in context: Context) -> ScheduleEntry {
        ScheduleEntry(date: .now, schedule: nil, placeholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (ScheduleEntry) -> Void) {
        completion(ScheduleEntry(date: .now, schedule: WidgetStore.read(), theme: WidgetStore.readTheme() ?? ScheduleTheme(), placeholder: context.isPreview))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ScheduleEntry>) -> Void) {
        let now = Date()
        let schedule = WidgetStore.read()
        let theme = WidgetStore.readTheme() ?? ScheduleTheme()
        let nextMidnight = UniversityCalendar.calendar.startOfDay(for: UniversityCalendar.addDays(1, to: now))
        let changes = (schedule?.day(containing: now)?.classes ?? [])
            .flatMap { [$0.start, $0.end].compactMap { $0 } }
            .filter { $0 > now && $0 < nextMidnight }
        let times = [now] + Array(Set(changes)).sorted() + [nextMidnight]
        completion(Timeline(entries: times.map { ScheduleEntry(date: $0, schedule: schedule, theme: theme) },
                            policy: .after(nextMidnight.addingTimeInterval(60))))
    }
}

private struct ScheduleWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ScheduleEntry
    let nextOnly: Bool

    private var theme: ScheduleTheme { entry.theme }
    private var day: WidgetSchedule.Day? { entry.schedule?.day(containing: entry.date) }
    private var displayed: [WidgetSchedule.Class] {
        nextOnly ? entry.schedule?.nextClasses(after: entry.date) ?? [] : day?.classes ?? []
    }
    private var limit: Int { nextOnly ? (family == .systemSmall ? 1 : 2) : (family == .systemLarge ? 6 : 3) }
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(nextOnly ? "Ближайшая пара" : "Расписание на сегодня")
                .font(.system(.headline, design: theme.fontDesign))
                .foregroundStyle(theme.accent)
                .widgetAccentable()
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            if let schedule = entry.schedule {
                Text(schedule.label).font(.caption).foregroundStyle(theme.muted).lineLimit(1)
            }
            if entry.placeholder && displayed.isEmpty {
                Text("08:30–10:05").font(.caption.monospacedDigit())
                Text("Название пары").font(.subheadline)
            } else if displayed.isEmpty {
                Text(day == nil ? "Открой Shhdule и загрузи расписание." : (nextOnly ? "Ближайших пар нет в загруженном расписании." : "Сегодня нет пар"))
                    .font(.caption)
                    .foregroundStyle(theme.muted)
            } else {
                ForEach(Array(displayed.prefix(limit))) { item in
                    VStack(alignment: .leading, spacing: 1) {
                        if nextOnly, let start = item.start,
                           !UniversityCalendar.calendar.isDate(entry.date, inSameDayAs: start) {
                            Text(UniversityCalendar.format(start, as: "EEE, d MMM", locale: "ru_RU"))
                                .font(.caption2)
                        }
                        Text(item.time).font(.caption2.monospacedDigit()).foregroundStyle(theme.muted)
                        Text(item.title).font(.caption.weight(.semibold)).lineLimit(nextOnly ? 2 : 1)
                        if nextOnly && !item.room.isEmpty {
                            Text(item.room).font(.caption2).foregroundStyle(theme.muted).lineLimit(1)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(theme.foreground)
        .containerBackground(for: .widget) { theme.background }
    }
}

private struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ShhduleToday", provider: ScheduleProvider()) { entry in
            ScheduleWidgetView(entry: entry, nextOnly: false)
        }
        .configurationDisplayName("Расписание Shhdule")
        .description("Пары на сегодня по московскому времени.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

private struct NextClassWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ShhduleNextClass", provider: ScheduleProvider()) { entry in
            ScheduleWidgetView(entry: entry, nextOnly: true)
        }
        .configurationDisplayName("Ближайшая пара")
        .description("Время, предмет и аудитория ближайшей пары.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct ShhduleWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        NextClassWidget()
    }
}
