import Foundation
import ScheduleCore
import SwiftUI
import UserNotifications

struct ReminderInputs: Equatable, Sendable {
    let classLead: Int
    let taskReminders: Bool
    let timetable: Data
    let tasks: Data
}

actor LocalReminders {
    static let shared = LocalReminders()
    private let prefix = "shhdule.reminder."
    private var revision = UUID()

    func refresh(_ settings: ReminderInputs) async {
        let marker = UUID()
        revision = marker
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        guard !Task.isCancelled, revision == marker else { return }
        let existing = await center.pendingNotificationRequests()
        guard !Task.isCancelled, revision == marker else { return }
        let now = Date()
        let desired = status == .authorized || status == .provisional
            ? requests(settings, now: now) : []
        let ids = Set(desired.map(\.identifier))
        let removed = existing.map(\.identifier).filter { $0.hasPrefix(prefix) && !ids.contains($0) }
        center.removePendingNotificationRequests(withIdentifiers: removed)
        for request in desired {
            guard !Task.isCancelled, revision == marker else { return }
            try? await center.add(request)
        }
    }

    private func requests(_ settings: ReminderInputs, now: Date) -> [UNNotificationRequest] {
        let calendar = UniversityCalendar.calendar
        let horizon = UniversityCalendar.addDays(7, to: now)
        var planned: [(date: Date, id: String, title: String, body: String)] = []
        if settings.classLead > 0,
           let schedule = try? JSONDecoder().decode(WidgetSchedule.self, from: settings.timetable) {
            for day in schedule.days {
                let timed = day.classes.compactMap { lesson in lesson.start.map { ($0, lesson) } }
                for (start, classes) in Dictionary(grouping: timed, by: { $0.0 }) {
                    let date = start.addingTimeInterval(-60 * Double(settings.classLead))
                    let body = classes.map { [$0.1.title, $0.1.room].filter { !$0.isEmpty }.joined(separator: " · ") }
                        .joined(separator: " / ")
                    planned.append((date, "class.\(Int(start.timeIntervalSince1970))",
                                    "Пара через \(settings.classLead) мин", body))
                }
            }
        }
        if settings.taskReminders,
           let tasks = try? JSONDecoder().decode([PersonalTask].self, from: settings.tasks) {
            for task in tasks where !task.done {
                let date: Date
                if task.timed {
                    date = task.date.addingTimeInterval(-30 * 60)
                } else {
                    date = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: task.date) ?? task.date
                }
                planned.append((date, "task.\(task.id.uuidString)", "Срок задания", task.title))
            }
        }
        return planned.filter { $0.date.timeIntervalSince(now) > 1 && $0.date < horizon }
            .sorted { $0.date < $1.date }.prefix(56).map { reminder in
                let content = UNMutableNotificationContent()
                content.title = reminder.title
                content.body = reminder.body
                content.sound = .default
                var components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second],
                                                         from: reminder.date)
                components.calendar = calendar
                components.timeZone = calendar.timeZone
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                return UNNotificationRequest(identifier: prefix + reminder.id, content: content, trigger: trigger)
            }
    }
}

struct ReminderSettings: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("classReminderMinutes") private var classLead = 0
    @AppStorage("taskRemindersEnabled") private var taskReminders = false
    @State private var showPermissionNotice = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("До начала пары", selection: Binding(
                        get: { classLead },
                        set: { minutes in
                            if minutes == 0 { classLead = 0 }
                            else { authorize { classLead = minutes } }
                        }
                    )) {
                        Text("Выкл.").tag(0)
                        ForEach([5, 10, 15, 30, 60], id: \.self) { Text("\($0) мин").tag($0) }
                    }
                    Toggle("Сроки заданий", isOn: Binding(
                        get: { taskReminders },
                        set: { enabled in
                            if !enabled { taskReminders = false }
                            else { authorize { taskReminders = true } }
                        }
                    ))
                } footer: {
                    Text("Для пар использую загруженное расписание. О задании напомню за 30 минут до срока или в 09:00 по Москве, если время не указано.")
                }
            }
            .navigationTitle("Напоминания")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Готово") { dismiss() }
                }
            }
            .alert("Уведомления выключены", isPresented: $showPermissionNotice) {
                Button("Закрыть", role: .cancel) {}
            } message: {
                Text("Разреши уведомления для Shhdule в настройках iPhone.")
            }
        }
    }

    private func authorize(_ apply: @escaping @MainActor () -> Void) {
        Task { @MainActor in
            let allowed = (try? await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound])) ?? false
            if allowed { apply() }
            else { showPermissionNotice = true }
        }
    }
}
