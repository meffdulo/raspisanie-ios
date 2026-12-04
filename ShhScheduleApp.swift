import SwiftUI

@main
struct ShhScheduleApp: App {
    @StateObject private var viewModel = ScheduleViewModel()
    
    var body: some Scene {
        WindowGroup {
            ScheduleView()
                .environmentObject(viewModel)
                .environment(\.theme, viewModel.theme)
                .environment(\.appFont, viewModel.font)
        }
    }
}
