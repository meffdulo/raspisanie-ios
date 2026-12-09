import ScheduleCore
import SwiftUI

struct PersonalTask: Codable, Identifiable {
    var id = UUID()
    var title = ""
    var details = ""
    var date: Date
    var timed = false
    var lesson: String?
    var done = false
}

struct TaskScreen: View {
    let date: Date
    let initialDraft: PersonalTask?
    @Environment(\.dismiss) private var dismiss
    @AppStorage("personalTasks.v1") private var stored = Data()
    @State private var draft: PersonalTask?
    @State private var presentedDraft = false
    @State private var pendingDeletion: PersonalTask?

    private var tasks: [PersonalTask] {
        (try? JSONDecoder().decode([PersonalTask].self, from: stored)) ?? []
    }

    var body: some View {
        NavigationStack {
            List {
                section("Открытые", tasks: tasks.filter { !$0.done })
                section("Выполненные", tasks: tasks.filter(\.done))
            }
            .overlay {
                if tasks.isEmpty {
                    ContentUnavailableView("Нет заданий", systemImage: "checklist")
                }
            }
            .navigationTitle("Задания")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Добавить задание", systemImage: "plus") {
                        draft = PersonalTask(date: date)
                    }
                    .accessibilityIdentifier("add-task")
                }
            }
        }
        .sheet(item: $draft) { item in
            TaskEditor(item: item, onSave: save)
        }
        .alert("Удалить задание?", isPresented: Binding(
            get: { pendingDeletion != nil },
            set: { if !$0 { pendingDeletion = nil } }
        ), presenting: pendingDeletion) { item in
            Button("Удалить", role: .destructive) {
                write(tasks.filter { $0.id != item.id })
            }
            Button("Отмена", role: .cancel) {}
        } message: { item in
            Text(item.title)
        }
        .onAppear {
            if !presentedDraft, let initialDraft {
                presentedDraft = true
                draft = initialDraft
            }
        }
    }

    private func section(_ title: String, tasks: [PersonalTask]) -> some View {
        let sorted = tasks.sorted { $0.date < $1.date }
        return Section(title) {
            ForEach(sorted) { item in
                HStack(alignment: .top, spacing: 4) {
                    Button {
                        draft = item
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title)
                                .foregroundStyle(item.done ? Color.secondary : Color.primary)
                            Text(deadline(item)).font(.caption).foregroundStyle(.secondary)
                            if let lesson = item.lesson {
                                Text(lesson).font(.caption).foregroundStyle(.secondary)
                            }
                            if !item.details.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                Text(item.details).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    Button {
                        var changed = item
                        changed.done.toggle()
                        save(changed)
                    } label: {
                        Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(item.done ? "Открыть задание заново" : "Отметить выполненным")
                    Menu {
                        Button("Изменить", systemImage: "pencil") { draft = item }
                        Button(role: .destructive) {
                            pendingDeletion = item
                        } label: {
                            Label("Удалить", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Действия с заданием")
                    .accessibilityIdentifier("task-actions")
                }
                .swipeActions(allowsFullSwipe: false) {
                    Button(role: .destructive) {
                        pendingDeletion = item
                    } label: {
                        Label("Удалить", systemImage: "trash")
                    }
                }
            }
        }
    }

    private func deadline(_ item: PersonalTask) -> String {
        UniversityCalendar.format(item.date, as: item.timed ? "d MMMM, HH:mm" : "d MMMM", locale: "ru_RU")
    }

    private func save(_ item: PersonalTask) {
        write(tasks.filter { $0.id != item.id } + [item])
    }

    private func write(_ items: [PersonalTask]) {
        if let encoded = try? JSONEncoder().encode(items) { stored = encoded }
    }
}

private struct TaskEditor: View {
    @State var item: PersonalTask
    let onSave: (PersonalTask) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("Название", text: $item.title)
                    .accessibilityIdentifier("task-title")
                TextField("Описание", text: $item.details, axis: .vertical)
                if let lesson = item.lesson {
                    LabeledContent("Пара", value: lesson)
                }
                DatePicker("Срок", selection: $item.date,
                           displayedComponents: item.timed ? [.date, .hourAndMinute] : .date)
                Toggle("Указать время", isOn: $item.timed)
            }
            .environment(\.calendar, UniversityCalendar.calendar)
            .environment(\.timeZone, UniversityCalendar.calendar.timeZone)
            .navigationTitle("Задание")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        item.title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !item.timed { item.date = UniversityCalendar.calendar.startOfDay(for: item.date) }
                        onSave(item)
                        dismiss()
                    }
                    .disabled(item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
