import SwiftUI

struct ThemeSettings: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ScheduleTheme
    let onSave: (ScheduleTheme) -> Void

    init(theme: ScheduleTheme, onSave: @escaping (ScheduleTheme) -> Void) {
        _draft = State(initialValue: theme)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Предпросмотр") {
                    VStack(alignment: .leading, spacing: 7) {
                        Label("Ближайшая пара", systemImage: "calendar")
                            .foregroundStyle(draft.accent)
                            .font(.system(.headline, design: draft.fontDesign))
                        Text("08:30–10:05 · Ауд. 101")
                            .foregroundStyle(draft.muted)
                            .font(.caption.monospacedDigit())
                        Text("Физика").font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(draft.foreground)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(draft.background, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(draft.border))
                    .listRowBackground(Color.clear)
                }
                Section("Тема") {
                    ForEach(ScheduleTheme.Preset.allCases) { preset in
                        Button {
                            draft.preset = preset
                        } label: {
                            HStack {
                                Text(preset.rawValue)
                                Spacer()
                                if draft.preset == preset {
                                    Image(systemName: "checkmark").accessibilityHidden(true)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(draft.preset == preset ? .isSelected : [])
                    }
                }
                if draft.preset == .custom {
                    Section("Цвета") {
                        Picker("Фон", selection: $draft.surface) {
                            ForEach(ThemeSurface.allCases) { color in
                                Text(color.rawValue).tag(color)
                            }
                        }
                        Picker("Акцент", selection: $draft.highlight) {
                            ForEach(ThemeHighlight.allCases) { color in
                                Text(color.rawValue).tag(color)
                            }
                        }
                        Button("Сбросить цвета") {
                            draft.surface = .ink
                            draft.highlight = .lavender
                        }
                    }
                }
                Section("На домашнем экране") {
                    Text("Удерживай пустое место на домашнем экране → «Изменить» → «Добавить виджет» → Shhdule. Выбери «Расписание Shhdule» или «Ближайшая пара».")
                    Text("Оба виджета используют выбранную тему. В тонированном режиме цвета выбирает iOS.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Тема и виджеты")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        onSave(draft)
                        dismiss()
                    }
                }
            }
        }
    }
}
