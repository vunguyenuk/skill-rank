import SwiftUI
import UserNotifications
import UIKit

@main
struct SkillRankApp: App {
    @AppStorage("appearance") private var appearance = "dark"
    @AppStorage(L10n.key) private var language = "system"
    @State private var store = BoardStore()
    @State private var saved = SavedSkills()

    init() {
        FontRegistrar.registerBundledFonts()
        // Preserve native Liquid Glass and its accessibility semantics; explicitly
        // supply the selected item color at the UIKit bridge as well as SwiftUI.
        let tabAccent = UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? 0xFA681D : 0xB8430A)
        }
        UITabBar.appearance().tintColor = tabAccent
        UITabBarItem.appearance().setTitleTextAttributes([.foregroundColor: tabAccent], for: .selected)
        #if DEBUG
        if BoardStore.uiTestMode != nil {
            let e = ProcessInfo.processInfo.environment
            UserDefaults.standard.set(e["SKILLRANK_UI_ONBOARDED"] == "yes", forKey: "onboarded")
            UserDefaults.standard.set(e["SKILLRANK_UI_APPEARANCE"] ?? "dark", forKey: "appearance")
            UserDefaults.standard.set(e["SKILLRANK_UI_LANGUAGE"] ?? "en", forKey: L10n.key)
            UserDefaults.standard.set("Design,Engineering", forKey: "selectedFields")
            UserDefaults.standard.set(8 * 60, forKey: DailyNotification.minutesKey)
            UserDefaults.standard.set(e["SKILLRANK_UI_TIPS"] != "yes", forKey: "todayTipsSeen")
            UserDefaults.standard.set(true, forKey: "notificationsOffNoteHidden")
        } else {
            SettingsSync.shared.start()
        }
        #else
        SettingsSync.shared.start()
        #endif
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .id(language) // Rebuild navigation labels consistently on a language change.
                .environment(\.locale, L10n.locale)
                .environment(store)
                .environment(saved)
                #if DEBUG
                .modifier(QATextSizeModifier())
                #endif
                // Teera tối là mặc định (Vu chốt 21/12). Chế độ sáng đã có đủ màu, bật ở bước Settings.
                .preferredColorScheme(appearance == "system" ? nil : (appearance == "light" ? .light : .dark))
                .task { await store.refresh() }
        }
        .backgroundTask(.appRefresh(BackgroundRefresh.identifier)) { await BackgroundRefresh.run() }
    }
}

/// Thanh tab có sẵn của iPhone: Today, Saved.
struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(BoardStore.self) private var store
    @Environment(SavedSkills.self) private var saved
    @State private var selection: AppTab =
        (ProcessInfo.processInfo.arguments.contains("-ci-saved-compare") ||
         ProcessInfo.processInfo.arguments.contains("-ci-saved-hint")) ? .saved : .today
    @AppStorage("onboarded") private var onboarded = false
    @AppStorage("appearance") private var tabAppearance = "dark"

    private var tabColorScheme: ColorScheme? {
        tabAppearance == "system" ? nil : (tabAppearance == "light" ? .light : .dark)
    }

    enum AppTab: Hashable { case today, saved }

    /// Bản dựng thử trên máy Mac của GitHub mở thẳng vào app để chụp màn Today và chi tiết.
    private var skipsOnboarding: Bool {
        ProcessInfo.processInfo.arguments.contains("-ci-open-first-skill")
            || ProcessInfo.processInfo.arguments.contains("-ci-skip-onboarding")
            || ProcessInfo.processInfo.arguments.contains("-ci-saved-compare")
            || ProcessInfo.processInfo.arguments.contains("-ci-saved-hint")
    }

    var body: some View {
        if ProcessInfo.processInfo.arguments.contains("-ci-share-card") {
            // Chỉ cho máy kiểm: hiện ảnh chia sẻ của skill đầu bảng để chụp lại.
            ZStack {
                Color.black.ignoresSafeArea()
                if let board = store.board, let first = board.skills.first(where: { !$0.hasFailedAudit }) {
                    ShareCard(skill: first, boardDate: board.date)
                }
            }
        } else if onboarded || skipsOnboarding {
            tabs
        } else {
            OnboardingView()
        }
    }

    private var tabs: some View {
        // Icon của Teera: tab đang chọn dùng bản tô đặc, như trong Figma.
        TabView(selection: $selection) {
            Tab(L10n.t("Today"), image: selection == .today ? "teera-sun-03-solid" : "teera-sun-03", value: AppTab.today) {
                TodayView()
                    .toolbarColorScheme(tabColorScheme, for: .tabBar)
            }
            Tab(L10n.t("Saved"), image: selection == .saved ? "teera-library-solid" : "teera-library", value: AppTab.saved) {
                SavedView()
                    .toolbarColorScheme(tabColorScheme, for: .tabBar)
            }
        }
        .tint(Color.sr.accentEmberText)
        .accentColor(Color.sr.accentEmberText)
        // Widget: skillrank://skill/<key> mở trang chi tiết, skillrank://today mở Today.
        .onOpenURL { url in
            guard url.scheme == "skillrank" else { return }
            selection = .today
            if url.host == "skill" {
                let key = url.pathComponents.dropFirst().joined(separator: "/").removingPercentEncoding ?? ""
                if !key.isEmpty { store.pendingSkillKey = key }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await store.refresh() } }
        }
        // Có bảng mới: đặt thông báo hằng ngày theo bảng này và xin lượt chạy nền tiếp theo.
        .onChange(of: store.board?.date, initial: true) { _, _ in
            #if DEBUG
            if BoardStore.uiTestMode != nil { return }
            #endif
            guard let board = store.board else { return }
            Task { await DailyNotification.prepare(for: board) }
            BackgroundRefresh.submit(after: board.generatedAt)
        }
        // Cảnh báo có thể thay đổi khi bộ gom chạy lại trong cùng ngày, hoặc khi iCloud thêm Saved.
        .onChange(of: store.board, initial: true) { _, board in
            #if DEBUG
            if BoardStore.uiTestMode != nil { return }
            #endif
            guard let board else { return }
            let keys = saved.keys
            Task { await SavedWatch.run(board: board, savedKeys: keys) }
        }
        .onChange(of: saved.keys) { _, keys in
            #if DEBUG
            if BoardStore.uiTestMode != nil { return }
            #endif
            guard let board = store.board else { return }
            Task { await SavedWatch.run(board: board, savedKeys: keys) }
        }
        .task {
            NotificationDelegate.shared.onOpenSkill = { key, safetyAlert in
                if safetyAlert {
                    selection = .saved
                    store.pendingSkillKey = nil
                } else {
                    selection = .today
                    store.pendingSkillKey = key
                }
            }
        }
    }
}


#if DEBUG
private struct QATextSizeModifier: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if ProcessInfo.processInfo.environment["SKILLRANK_UI_LARGE_TEXT"] == "yes" {
            content.dynamicTypeSize(.accessibility3)
        } else { content }
    }
}
#endif
