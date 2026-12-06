import Foundation
import ScheduleCore
import SwiftUI

struct UniversityContactsScreen: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("rsreuContacts.v1") private var cached = Data()
    @State private var contacts: [UniversityContact] = []
    @State private var query = ""
    @State private var loading = false
    @State private var error: String?

    private var visible: [UniversityContact] {
        let terms = query.split(whereSeparator: \.isWhitespace)
        return contacts.filter { contact in
            let text = [contact.name, contact.section, contact.room, contact.cityPhone, contact.extensionNumber]
                .joined(separator: " ")
            return terms.allSatisfy { text.localizedCaseInsensitiveContains(String($0)) }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if let error {
                    Text(error).font(.footnote).foregroundStyle(.secondary)
                }
                if loading && contacts.isEmpty {
                    ProgressView("Загрузка справочника…")
                } else if visible.isEmpty && error == nil {
                    ContentUnavailableView("Нет результатов", systemImage: "magnifyingglass")
                }
                ForEach(visible) { contact in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(contact.name).font(.headline)
                        if !contact.section.isEmpty {
                            Text(contact.section).font(.caption).foregroundStyle(.secondary)
                        }
                        if !contact.room.isEmpty {
                            LabeledContent("Аудитория", value: contact.room)
                        }
                        if !contact.extensionNumber.isEmpty {
                            LabeledContent("Внутренний", value: contact.extensionNumber)
                        }
                        if let url = contact.dialURL {
                            Link(destination: url) { Label(contact.cityPhone, systemImage: "phone") }
                        } else if !contact.cityPhone.isEmpty {
                            Text(contact.cityPhone)
                        }
                    }
                }
                Link("Справочник на сайте РГРТУ", destination: UniversityContacts.url)
            }
            .navigationTitle("Контакты РГРТУ")
            .searchable(text: $query, prompt: "Кафедра, телефон или аудитория")
            .refreshable { await refresh() }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .task {
            contacts = (try? JSONDecoder().decode([UniversityContact].self, from: cached)) ?? []
            await refresh()
        }
    }

    @MainActor private func refresh() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            var request = URLRequest(url: UniversityContacts.url)
            request.timeoutInterval = 15
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  http.url?.scheme == "https", http.url?.host == "rsreu.ru",
                  data.count <= 2 * 1_024 * 1_024, let html = String(data: data, encoding: .utf8) else {
                throw ScheduleError.invalidResponse
            }
            let updated = try await Task.detached(priority: .utility) { try UniversityContacts.parse(html) }.value
            try Task.checkCancellation()
            guard !updated.isEmpty else { throw ScheduleError.unexpectedFormat }
            contacts = updated
            cached = try JSONEncoder().encode(updated)
            error = nil
        } catch {
            if !Task.isCancelled {
                self.error = contacts.isEmpty ? "Не удалось загрузить справочник. Потяни список вниз, чтобы повторить."
                    : "Справочник не обновился. Показана сохранённая копия."
            }
        }
    }
}
