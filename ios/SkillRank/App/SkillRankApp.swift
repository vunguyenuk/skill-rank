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

/// Thanh tab có sẵn của iPhone (Figma 402:7015, 02/01): Explore, Search, Watch, Settings.
struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @Environment(BoardStore.self) private var store
    @Environment(SavedSkills.self) private var saved
    @State private var selection: AppTab =
        (BoardStore.captureFlag("-ci-saved-compare") ||
         BoardStore.captureFlag("-ci-saved-hint")) ? .watch : .explore
    @AppStorage("onboarded") private var onboarded = false
    @AppStorage("appearance") private var tabAppearance = "dark"

    private var tabColorScheme: ColorScheme? {
        tabAppearance == "system" ? nil : (tabAppearance == "light" ? .light : .dark)
    }

    /// Thứ tự tab và icon của Teera ở một chỗ, để cầu nối tô màu thanh tab luôn khớp số tab thật.
    enum AppTab: Hashable, CaseIterable {
        case explore, search, watch, settings
        var outlineIcon: String {
            switch self {
            case .explore: return "teera-sun-03"
            case .search: return "teera-search-01"
            case .watch: return "teera-library"
            case .settings: return "teera-settings-02"
            }
        }
        var solidIcon: String { outlineIcon + "-solid" }
        var index: Int { Self.allCases.firstIndex(of: self) ?? 0 }
    }

    /// Bản dựng thử trên máy Mac của GitHub mở thẳng vào app để chụp màn Today và chi tiết.
    private var skipsOnboarding: Bool {
        BoardStore.captureFlag("-ci-open-first-skill")
            || BoardStore.captureFlag("-ci-skip-onboarding")
            || BoardStore.captureFlag("-ci-saved-compare")
            || BoardStore.captureFlag("-ci-saved-hint")
    }

    var body: some View {
        if BoardStore.captureFlag("-ci-share-card") {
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

    private func nativeTabIcon(outline: String, solid: String, selected: Bool) -> Image {
        let dark = (tabColorScheme ?? colorScheme) == .dark
        if selected, let icon = UIImage(named: solid) {
            return Image(uiImage: icon.withTintColor(UIColor(hex: dark ? 0xFA681D : 0xB8430A), renderingMode: .alwaysOriginal))
                .renderingMode(.original)
        }
        return Image(outline).renderingMode(.template)
    }

    /// Mã skill từ liên kết skillrank://skill/<key> (dạng "chủ/kho#tên" hay "~#tên" như bộ gom ghi):
    /// chỉ nhận chuỗi ngắn, không có khoảng trắng hay ký tự điều khiển. Liên kết lạ thì chỉ mở Today, không tìm gì.
    static func isValidSkillKey(_ key: String) -> Bool {
        guard !key.isEmpty, key.count <= 300 else { return false }
        let banned = CharacterSet.whitespacesAndNewlines.union(.controlCharacters).union(.illegalCharacters)
        return !key.unicodeScalars.contains(where: banned.contains)
    }

    private var tabs: some View {
        // Icon của Teera: tab đang chọn dùng bản tô đặc, như trong Figma.
        TabView(selection: $selection) {
            Tab(value: AppTab.explore) {
                TodayView()
                    .toolbarColorScheme(tabColorScheme, for: .tabBar)
            } label: {
                Label { Text(L10n.choose("Explore", "Khám phá")) } icon: {
                    nativeTabIcon(outline: AppTab.explore.outlineIcon, solid: AppTab.explore.solidIcon, selected: selection == .explore)
                }
            }
            Tab(value: AppTab.search) {
                SearchView()
                    .toolbarColorScheme(tabColorScheme, for: .tabBar)
            } label: {
                Label { Text(L10n.choose("Search", "Tìm")) } icon: {
                    nativeTabIcon(outline: AppTab.search.outlineIcon, solid: AppTab.search.solidIcon, selected: selection == .search)
                }
            }
            Tab(value: AppTab.watch) {
                SavedView()
                    .toolbarColorScheme(tabColorScheme, for: .tabBar)
            } label: {
                Label { Text(L10n.choose("Watch", "Theo dõi")) } icon: {
                    nativeTabIcon(outline: AppTab.watch.outlineIcon, solid: AppTab.watch.solidIcon, selected: selection == .watch)
                }
            }
            Tab(value: AppTab.settings) {
                NavigationStack {
                    SettingsView()
                        .toolbar(.hidden, for: .navigationBar)
                }
                .toolbarColorScheme(tabColorScheme, for: .tabBar)
            } label: {
                Label { Text(L10n.t("Settings")) } icon: {
                    nativeTabIcon(outline: AppTab.settings.outlineIcon, solid: AppTab.settings.solidIcon, selected: selection == .settings)
                }
            }
        }
        .tint(Color.sr.accentEmberText)
        .background {
            NativeTabAccentBridge(selectedIndex: selection.index,
                                  icons: AppTab.allCases.map { ($0.outlineIcon, $0.solidIcon) },
                                  dark: (tabColorScheme ?? colorScheme) == .dark)
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        // Widget: skillrank://skill/<key> mở trang chi tiết, skillrank://today mở Today.
        .onOpenURL { url in
            guard url.scheme == "skillrank" else { return }
            selection = .explore
            if url.host == "skill" {
                let key = url.pathComponents.dropFirst().joined(separator: "/").removingPercentEncoding ?? ""
                if Self.isValidSkillKey(key) { store.pendingSkillKey = key }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task {
                    await store.refresh()
                    #if DEBUG
                    if BoardStore.uiTestMode != nil { return }
                    #endif
                    if let board = store.board {
                        await DailyNotification.prepare(for: board)
                        await SavedWatch.run(board: board, savedKeys: saved.keys)
                    }
                }
            }
        }
        // Có bảng mới: đặt thông báo hằng ngày theo bảng này và xin lượt chạy nền tiếp theo.
        .onChange(of: store.board?.revision, initial: true) { _, _ in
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
                    selection = .watch
                    store.pendingSkillKey = nil
                } else {
                    selection = .explore
                    store.pendingSkillKey = key
                }
            }
        }
    }
}

/// iOS 26's native glass tab can ignore SwiftUI tint and global UIAppearance.
/// Keep TabView and its native selection/accessibility; configure the two real
/// UITabBarItems with original-color selected glyphs and selected title tint.
private struct NativeTabAccentBridge: UIViewRepresentable {
    let selectedIndex: Int
    /// (outline, solid) theo đúng thứ tự tab; số tab lấy từ AppTab nên thêm tab không làm cầu nối lặng lẽ ngừng tô màu.
    let icons: [(String, String)]
    let dark: Bool

    func makeUIView(context: Context) -> Probe { Probe(frame: .zero) }

    func updateUIView(_ view: Probe, context: Context) {
        view.selectedIndex = selectedIndex
        view.icons = icons
        view.dark = dark
        view.schedule()
    }

    final class Probe: UIView {
        var selectedIndex = 0
        var icons: [(String, String)] = []
        var dark = true
        private var scheduled = false
        private var lastKey: String?
        private weak var lastBar: UITabBar?
        private var lastItems: [ObjectIdentifier] = []

        override func didMoveToWindow() {
            super.didMoveToWindow()
            schedule()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            schedule()
        }

        func schedule() {
            guard window != nil, !scheduled else { return }
            scheduled = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.scheduled = false
                self.apply()
            }
        }

        private func findTabBar(in view: UIView) -> UITabBar? {
            if let bar = view as? UITabBar, bar.items?.count == icons.count { return bar }
            for child in view.subviews {
                if let bar = findTabBar(in: child) { return bar }
            }
            return nil
        }

        private func apply() {
            guard let window, let bar = findTabBar(in: window),
                  let items = bar.items, !icons.isEmpty, items.count == icons.count,
                  items.indices.contains(selectedIndex) else { return }
            let accent = UIColor(hex: dark ? 0xFA681D : 0xB8430A)
            let textAccent = UIColor(hex: dark ? 0xFCA777 : 0xB8430A)
            let identities = items.map { ObjectIdentifier($0) }
            let key = "\(selectedIndex):\(dark)"
            // Reapply if SwiftUI rebuilt or retinted the active item. Avoid
            // unnecessary appearance/layout invalidation on the steady frame.
            let changed = lastBar !== bar || lastItems != identities || lastKey != key
            let active = items[selectedIndex]
            guard changed || active.image?.renderingMode != .alwaysOriginal ||
                    active.selectedImage?.renderingMode != .alwaysOriginal else { return }
            lastBar = bar
            lastItems = identities
            lastKey = key

            bar.tintColor = accent
            for (index, item) in items.enumerated() {
                let colored = UIImage(named: icons[index].1)?.withTintColor(accent, renderingMode: .alwaysOriginal)
                let outline = UIImage(named: icons[index].0)?.withRenderingMode(.alwaysTemplate)
                item.selectedImage = colored
                item.image = index == selectedIndex ? colored : outline
                item.setTitleTextAttributes([.foregroundColor: textAccent], for: .selected)
            }
            // Copy and modify only selected foregrounds: preserve platform glass,
            // background, layout, unselected appearance and native interaction.
            let standard = bar.standardAppearance
            for layout in [standard.stackedLayoutAppearance, standard.inlineLayoutAppearance, standard.compactInlineLayoutAppearance] {
                layout.selected.iconColor = accent
                layout.selected.titleTextAttributes = [.foregroundColor: textAccent]
            }
            bar.standardAppearance = standard
            if let edge = bar.scrollEdgeAppearance {
                for layout in [edge.stackedLayoutAppearance, edge.inlineLayoutAppearance, edge.compactInlineLayoutAppearance] {
                    layout.selected.iconColor = accent
                    layout.selected.titleTextAttributes = [.foregroundColor: textAccent]
                }
                bar.scrollEdgeAppearance = edge
            }
        }
    }
}


#if DEBUG
/// Sheets do not inherit a dynamicTypeSize set on the root, so detail sheets apply it too.
struct QATextSizeModifier: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if ProcessInfo.processInfo.environment["SKILLRANK_UI_LARGE_TEXT"] == "yes" {
            content.dynamicTypeSize(.accessibility3)
        } else { content }
    }
}
#endif
