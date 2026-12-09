import ScheduleCore
import SwiftUI

@main
struct ShhScheduleApp: App {
    var body: some Scene {
        WindowGroup {
            root
        }
    }

    @ViewBuilder private var root: some View {
        #if DEBUG
        if let source = FixtureTransport.source {
            ScheduleScreen(source: source, date: FixtureTransport.date, cache: FixtureTransport.cache)
                .defaultAppStorage(FixtureTransport.defaults)
        } else {
            ScheduleScreen(source: RsreuSource())
        }
        #else
        ScheduleScreen(source: RsreuSource())
        #endif
    }
}

extension ScheduleMode {
    var russianTitle: String {
        switch self {
        case .group: return "Группы"
        case .lecturer: return "Преподаватели"
        case .classroom: return "Аудитории"
        case .polytech: return "Политех"
        case .custom: return "Своя группа"
        }
    }
}
