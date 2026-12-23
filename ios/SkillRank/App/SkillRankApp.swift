import SwiftUI

@main
struct SkillRankApp: App {
    @State private var store = BoardStore()
    @State private var saved = SavedSkills()

    init() {
        FontRegistrar.registerBundledFonts()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(saved)
                // Teera tối là mặc định (Vu chốt 21/12). Chế độ sáng đã có đủ màu, bật ở bước Settings.
                .preferredColorScheme(.dark)
                .task { await store.refresh() }
        }
    }
}

/// Thanh tab có sẵn của iPhone: Today, Saved.
struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(BoardStore.self) private var store
    @State private var selection: AppTab = .today

    enum AppTab: Hashable { case today, saved }

    var body: some View {
        // Icon chấm của bộ SkillRank: tab đang chọn dùng kiểu Bold, như trong Figma.
        TabView(selection: $selection) {
            Tab("Today", image: selection == .today ? "teera-sun-03-solid" : "teera-sun-03", value: AppTab.today) {
                TodayView()
            }
            Tab("Saved", image: selection == .saved ? "teera-library-solid" : "teera-library", value: AppTab.saved) {
                SavedView()
            }
        }
        .tint(Color.sr.accentEmber)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await store.refresh() } }
        }
    }
}
