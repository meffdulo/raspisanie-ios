import SwiftUI

struct BrowseFilterView: View {
    @Environment(\.theme) var theme: ScheduleTheme
    @Environment(\.appFont) var font: AppFont
    @Environment(\.language) var language: AppLanguage
    
    let filter: BrowseFilter
    let options: [BrowseOption]
    let selectedValue: String?
    let onSelect: (BrowseOption) -> Void
    let onDismiss: () -> Void
    
    @State private var searchText = ""
    @FocusState private var isSearchFocused: Bool
    
    private var filteredOptions: [BrowseOption] {
        if searchText.isEmpty { return options }
        let terms = searchText.lowercased().split(separator: " ")
        return options.filter { opt in
            terms.allSatisfy { opt.label.lowercased().contains($0) }
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text(filter.label)
                    .font(font.font(size: 16, weight: .medium))
                    .foregroundStyle(theme.primary)
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(theme.primary)
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(theme.surface)
            
            Divider()
                .background(theme.border)
            
            // Search
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16))
                    .foregroundStyle(theme.muted)
                TextField(language == .russian ? "Поиск…" : "Search…", text: $searchText)
                    .font(font.font(size: 15))
                    .foregroundStyle(theme.primary)
                    .focused($isSearchFocused)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .submitLabel(.search)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(theme.background)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(theme.border, lineWidth: 1)
            )
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(theme.surface)
            
            Divider()
                .background(theme.border)
            
            // Options list
            if filteredOptions.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 28))
                        .foregroundStyle(theme.muted.opacity(0.5))
                    Text(language == .russian ? "Ничего не найдено" : "No matches")
                        .font(font.font(size: 15))
                        .foregroundStyle(theme.muted)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
                .background(theme.surface)
            } else {
                List {
                    // "All / Clear" option
                    Button(action: { onSelect(BrowseOption(value: "", label: language == .russian ? "Все" : "All")) }) {
                        HStack {
                            Text(language == .russian ? "Все" : "All")
                                .font(font.font(size: 15))
                                .foregroundStyle(theme.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 12)
                                .padding(.horizontal, 16)
                            if selectedValue == nil || selectedValue!.isEmpty {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(theme.accent)
                                    .padding(.trailing, 16)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(theme.surface)
                    .listRowSeparatorTint(theme.border)
                    
                    ForEach(filteredOptions) { option in
                        Button(action: { onSelect(option) }) {
                            HStack {
                                Text(option.label)
                                    .font(font.font(size: 15))
                                    .foregroundStyle(theme.primary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 12)
                                    .padding(.horizontal, 16)
                                    .lineLimit(2)
                                if selectedValue == option.value {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(theme.accent)
                                        .padding(.trailing, 16)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(theme.surface)
                        .listRowSeparatorTint(theme.border)
                    }
                }
                .listStyle(.plain)
                .background(theme.surface)
            }
        }
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(radius: 20)
        .padding(.horizontal, 16)
        .onAppear { isSearchFocused = true }
    }
}

extension EnvironmentValues {
    var language: AppLanguage {
        get { self[LanguageKey.self] }
        set { self[LanguageKey.self] = newValue }
    }
}

private struct LanguageKey: EnvironmentKey {
    static let defaultValue: AppLanguage = .russian
}
