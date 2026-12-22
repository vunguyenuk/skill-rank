import SwiftUI

@main
struct SkillRankApp: App {
    @State private var store = BoardStore()

    init() {
        FontRegistrar.registerBundledFonts()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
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

    var body: some View {
        TabView {
            Tab("Today", systemImage: "sun.max") {
                TodayView()
            }
            Tab("Saved", systemImage: "bookmark") {
                SavedView()
            }
        }
        .tint(Color.sr.accentEmber)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await store.refresh() } }
        }
    }
}
