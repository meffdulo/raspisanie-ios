import SwiftUI

struct BrowseTargetView: View {
    @EnvironmentObject var viewModel: ScheduleViewModel
    @Environment(\.theme) var theme: ScheduleTheme
    @Environment(\.appFont) var font: AppFont
    @Environment(\.language) var language: AppLanguage
    
    let mode: BrowseMode
    let target: BrowseTarget
    let onBack: () -> Void
    let onRefresh: () -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            // Header with target info
            VStack(spacing: 4) {
                HStack {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(theme.primary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    
                    VStack(alignment: .leading, spacing: 1) {
                        Text(target.option.label)
                            .font(font.font(size: 15, weight: .medium))
                            .foregroundStyle(theme.primary)
                            .lineLimit(1)
                        if !target.filters.isEmpty {
                            Text(target.filters.map { "\($0.key): \($0.value)" }.joined(separator: " / "))
                                .font(font.font(size: 11))
                                .foregroundStyle(theme.muted)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    
                    Button(action: onRefresh) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(theme.primary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.browsePending.contains(viewModel.browseCacheKey(for: target, date: viewModel.selectedDate)))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .background(theme.surface)
            
            Divider()
                .background(theme.border)
            
            // Status bar
            let key = viewModel.browseCacheKey(for: target, date: viewModel.selectedDate)
            let isLoading = viewModel.browsePending.contains(key)
            let error = viewModel.browseErrors[key]
            
            HStack {
                if isLoading {
                    HStack(spacing: 6) {
                        ProgressView()
                            .tint(theme.primary)
                            .scaleEffect(0.7)
                        Text(language == .russian ? "Загрузка расписания…" : "Loading schedule…")
                            .font(font.font(size: 12))
                            .foregroundStyle(theme.muted)
                    }
                } else if let error = error {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(hex: "E8A2C7"))
                        Text("\(language == .russian ? "Ошибка" : "Error"): \(error)")
                            .font(font.font(size: 12))
                            .foregroundStyle(theme.muted)
                            .lineLimit(2)
                    }
                } else if let snap = viewModel.snapshot, snap.hasData {
                    Text(snap.status)
                        .font(font.font(size: 12))
                        .foregroundStyle(theme.muted)
                } else {
                    Text(language == .russian ? "Расписание не загружено" : "Schedule not loaded")
                        .font(font.font(size: 12))
                        .foregroundStyle(theme.muted)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(theme.surface)
            
            Divider()
                .background(theme.border)
            
            // Schedule content (reuses main schedule view logic)
            if let snap = viewModel.snapshot, snap.hasData, let lessons = snap.lessons {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(lessons.enumerated()), id: \.element.id) { idx, lesson in
                            LessonRowView(
                                lesson: lesson,
                                index: idx,
                                selectedDate: viewModel.selectedDate,
                                showTeachers: true, // always show teachers in browse mode
                                theme: theme,
                                font: font,
                                language: language
                            )
                            Divider()
                                .background(theme.border)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .background(theme.background)
            } else if let snap = viewModel.snapshot, snap.lessons == nil {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 32))
                        .foregroundStyle(theme.muted)
                    Text(language == .russian ? "Расписание недоступно" : "Schedule unavailable")
                        .font(font.font(size: 16))
                        .foregroundStyle(theme.primary)
                    Text(language == .russian ? "Нажмите обновить или выберите другую неделю" : "Tap refresh or choose another week")
                        .font(font.font(size: 13))
                        .foregroundStyle(theme.muted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.background)
            } else {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "calendar.badge.clock")
                        .font(.system(size: 32))
                        .foregroundStyle(theme.muted)
                    Text(language == .russian ? "Нет пар на этой неделе" : "No classes this week")
                        .font(font.font(size: 16))
                        .foregroundStyle(theme.primary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.background)
            }
        }
        .background(theme.background)
        .navigationBarHidden(true)
    }
}
