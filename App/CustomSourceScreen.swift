import ScheduleCore
import SwiftUI

struct CustomSourceScreen: View {
    let existing: ScheduleSelection?
    let onSelect: (ScheduleSelection) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var template = ""
    @State private var group = ""

    private var selectedGroup: String { group.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var selectedTemplate: String { template.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Группа", text: $group).autocorrectionDisabled()
                Section {
                    TextField("Адрес HTTPS", text: $template)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                } footer: {
                    Text("В адресе укажите {group} для группы и {week} для даты понедельника. Сервер должен возвращать расписание в формате JSON v1.")
                }
            }
            .navigationTitle("Свой источник")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        onSelect(ScheduleSelection(mode: .custom, filters: ["template": selectedTemplate],
                                                   option: .init(value: selectedGroup, label: selectedGroup)))
                        dismiss()
                    }
                    .disabled(CustomScheduleSource.url(template: selectedTemplate, group: selectedGroup, monday: Date()) == nil)
                }
            }
            .onAppear {
                group = existing?.option.label ?? ""
                template = existing?.filters["template"] ?? ""
            }
        }
    }
}
