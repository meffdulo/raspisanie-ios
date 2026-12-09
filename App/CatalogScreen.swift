import ScheduleCore
import SwiftUI

struct CatalogScreen: View {
    private struct Request: Equatable {
        let filters: [String: String]
        let revision: Int
    }

    let mode: ScheduleMode
    let source: any ScheduleSource
    let onSelect: (ScheduleSelection) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var filters: [String: String] = [:]
    @State private var catalog: ScheduleCatalog?
    @State private var query = ""
    @State private var error: String?
    @State private var revision = 0

    private var request: Request { Request(filters: filters, revision: revision) }
    private var matches: [ScheduleOption] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return (catalog?.options ?? []).filter { text.isEmpty || $0.label.localizedCaseInsensitiveContains(text) }
    }

    var body: some View {
        NavigationStack {
            List {
                if let catalog {
                    if !catalog.filters.isEmpty {
                        Section("Фильтры") {
                            ForEach(catalog.filters) { filter in
                                Picker(filter.label, selection: binding(for: filter, in: catalog.filters)) {
                                    Text("Все").tag("")
                                    ForEach(filter.options) { Text($0.label).tag($0.value) }
                                }
                            }
                        }
                    }
                    if matches.isEmpty {
                        Text(filters.isEmpty && mode == .group ? "Выберите факультет" : "Нет результатов")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(matches) { option in
                        Button(option.label) {
                            onSelect(ScheduleSelection(mode: mode, filters: filters, option: option))
                            dismiss()
                        }
                    }
                } else if let error {
                    Text(error)
                    Button("Повторить") { revision += 1 }
                } else {
                    ProgressView("Загрузка…")
                }
            }
            .accessibilityIdentifier("schedule-catalog")
            .searchable(text: $query, prompt: "Поиск")
            .navigationTitle(mode.russianTitle)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .task(id: request) { await load(request) }
    }

    private func binding(for filter: ScheduleFilter, in ordered: [ScheduleFilter]) -> Binding<String> {
        Binding {
            filters[filter.id] ?? ""
        } set: { newValue in
            var updated = filters
            for dependent in ordered.drop(while: { $0.id != filter.id }) {
                updated.removeValue(forKey: dependent.id)
            }
            if !newValue.isEmpty { updated[filter.id] = newValue }
            filters = updated
        }
    }

    @MainActor private func load(_ pending: Request) async {
        guard !Task.isCancelled, pending == request else { return }
        catalog = nil
        error = nil
        do {
            let result = try await source.catalog(mode: mode, filters: pending.filters)
            if !Task.isCancelled, pending == request { catalog = result }
        } catch {
            if !Task.isCancelled, pending == request { self.error = ScheduleError.displayMessage(for: error) }
        }
    }
}
