import SwiftUI

struct BrowseCatalogView: View {
    @EnvironmentObject var viewModel: ScheduleViewModel
    @Environment(\.theme) var theme: ScheduleTheme
    @Environment(\.font) var font: AppFont
    
    let mode: BrowseMode
    let onFilterTap: (BrowseFilter, [BrowseOption]) -> Void
    let onTargetTap: (BrowseOption) -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            if let state = viewModel.browseStates[mode] {
                if state.loading {
                    HStack {
                        Spacer()
                        ProgressView()
                            .tint(theme.primary)
                            .scaleEffect(0.8)
                        Text(viewModel.language == .russian ? "Загрузка каталога…" : "Loading catalog…")
                            .font(font.font(size: 13))
                            .foregroundStyle(theme.muted)
                            .padding(.leading, 8)
                        Spacer()
                    }
                    .frame(height: 60)
                } else if let error = state.error, !error.isEmpty {
                    VStack(spacing: 8) {
                        Text("⚠️")
                            .font(.system(size: 24))
                        Text(viewModel.language == .russian ? "Ошибка загрузки" : "Load failed")
                            .font(font.font(size: 15, weight: .medium))
                            .foregroundStyle(theme.primary)
                        Text(error)
                            .font(font.font(size: 12))
                            .foregroundStyle(theme.muted)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                        Button(action: { viewModel.loadBrowseCatalog(mode) }) {
                            Text(viewModel.language == .russian ? "Повторить" : "Retry")
                                .font(font.font(size: 13, weight: .medium))
                                .foregroundStyle(theme.onSelected)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 8)
                                .background(theme.selected)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity, minHeight: 120)
                } else if let catalog = state.catalog {
                    if !catalog.filters.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(catalog.filters) { filter in
                                    let selectedValue = state.filters[filter.name]
                                    let isSelected = selectedValue != nil && !selectedValue!.isEmpty
                                    let displayLabel = isSelected
                                        ? filter.options.first { $0.value == selectedValue }?.label ?? filter.label
                                        : filter.label
                                    FilterChipView(
                                        label: displayLabel,
                                        isActive: isSelected,
                                        theme: theme,
                                        font: font,
                                        action: { onFilterTap(filter, filter.options) }
                                    )
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                        }
                        .background(theme.surface)
                    }
                    
                    if !catalog.targets.isEmpty {
                        VStack(spacing: 0) {
                            HStack {
                                Text("\(viewModel.language == .russian ? "Найдено" : "Found"): \(catalog.targets.count) \(mode.label)")
                                    .font(font.font(size: 12))
                                    .foregroundStyle(theme.muted)
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                            .background(theme.surface)
                            
                            List {
                                ForEach(catalog.targets) { target in
                                    Button(action: { onTargetTap(target) }) {
                                        HStack {
                                            Text(target.label)
                                                .font(font.font(size: 14))
                                                .foregroundStyle(theme.primary)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .padding(.vertical, 10)
                                                .padding(.horizontal, 12)
                                            if viewModel.browseStates[mode]?.target?.option.value == target.value {
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 14, weight: .bold))
                                                    .foregroundStyle(theme.accent)
                                                    .padding(.trailing, 12)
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
                    } else {
                        VStack(spacing: 12) {
                            Image(systemName: "tray")
                                .font(.system(size: 32))
                                .foregroundStyle(theme.muted)
                            Text(viewModel.language == .russian ? "Нет доступных вариантов" : "No items available")
                                .font(font.font(size: 15))
                                .foregroundStyle(theme.muted)
                            Text(viewModel.language == .russian ? "Попробуйте изменить фильтры" : "Try changing filters")
                                .font(font.font(size: 12))
                                .foregroundStyle(theme.muted.opacity(0.7))
                        }
                        .frame(maxWidth: .infinity, minHeight: 120)
                        .background(theme.surface)
                    }
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "arrow.down.circle")
                            .font(.system(size: 32))
                            .foregroundStyle(theme.muted)
                        Text(viewModel.language == .russian ? "Каталог не загружен" : "Catalog not loaded")
                            .font(font.font(size: 15))
                            .foregroundStyle(theme.muted)
                        Button(action: { viewModel.loadBrowseCatalog(mode) }) {
                            Text(viewModel.language == .russian ? "Загрузить" : "Load")
                                .font(font.font(size: 13, weight: .medium))
                                .foregroundStyle(theme.onSelected)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 8)
                                .background(theme.selected)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity, minHeight: 120)
                    .background(theme.surface)
                }
            }
        }
        .background(theme.background)
    }
}

private struct FilterChipView: View {
    let label: String
    let isActive: Bool
    let theme: ScheduleTheme
    let font: AppFont
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(label)
                .font(font.font(size: 12))
                .foregroundStyle(isActive ? theme.onSelected : theme.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(isActive ? theme.selected : theme.surface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(isActive ? theme.selected : theme.border, lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}
