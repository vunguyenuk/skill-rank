import SwiftUI
import UserNotifications

/// Màn Settings (Figma "Settings · v2" 495:9595, 30/12): mỗi phần là dòng tóm tắt, chạm để mở trang riêng.
struct SettingsView: View {
    /// nil khi Settings là một tab (02/01): không có nút quay lại.
    var backTitle: String? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(SavedSkills.self) private var saved
    @AppStorage("selectedFields") private var selectedFieldsRaw = "Design,Engineering"
    /// Giờ nhận bảng, tính bằng phút từ 0:00 giờ máy. Mặc định 8:00 như Figma.
    @AppStorage("dailyBoardMinutes") private var dailyBoardMinutes = 8 * 60
    /// Báo khi skill đã lưu có kết quả kiểm an toàn mới là warn hoặc fail (SavedWatch).
    @AppStorage(SavedWatch.enabledKey) private var savedWatchOn = true
    @AppStorage(SavedWatch.excludedKey) private var excludedRaw = ""
    @State private var notificationsOn: Bool?
    @State private var pickingTime = false
    @State private var showsFields = false
    @State private var showsDailyUpdates = false
    @AppStorage("appearance") private var appearance = "dark"
    @AppStorage(L10n.key) private var language = "system"
    @State private var legalLinkFailed = false

    private var selected: Set<String> {
        Set(selectedFieldsRaw.split(separator: ",").map(String.init).filter { !$0.isEmpty })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ScreenHeader(title: L10n.t("Settings"))

                section(L10n.t("PERSONALIZE")) {
                    VStack(spacing: 0) {
                        SettingsRow(label: L10n.t("Your fields"), value: fieldsText) { showsFields = true }
                            .accessibilityIdentifier("settings-fields-row")
                        SettingsRow(label: L10n.t("Daily updates"), value: dailyUpdatesText, showsDivider: false) { showsDailyUpdates = true }
                            .accessibilityIdentifier("settings-daily-updates-row")
                    }
                }

                section(L10n.t("NOTIFICATIONS")) {
                    VStack(spacing: 0) {
                        SettingsRow(label: L10n.t("Alert time"), value: timeText) { pickingTime = true }
                            .accessibilityIdentifier("notify-time-row")
                        SettingsRow(label: L10n.t("Notifications"), value: notificationText, showsDivider: false) {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                    }
                }

                section(L10n.t("APP")) {
                    VStack(spacing: 0) {
                        SettingsMenuRow(label: L10n.t("Appearance"), value: appearanceText) {
                            Picker(L10n.t("Appearance"), selection: $appearance) {
                                Text(L10n.t("System")).tag("system")
                                Text(L10n.t("Light")).tag("light")
                                Text(L10n.t("Dark")).tag("dark")
                            }
                        }
                        .accessibilityIdentifier("appearance-picker")
                        SettingsMenuRow(label: L10n.choose("Language", "Ngôn ngữ"), value: languageText, showsDivider: false) {
                            Picker(L10n.choose("Language", "Ngôn ngữ"), selection: $language) {
                                Text(L10n.t("System")).tag("system")
                                Text("English").tag("en")
                                Text("Tiếng Việt").tag("vi")
                            }
                        }
                        .accessibilityIdentifier("language-picker")
                    }
                }

                section(L10n.choose("LEGAL & SUPPORT", "PHÁP LÝ & HỖ TRỢ")) {
                    VStack(spacing: 0) {
                        SettingsRow(label: L10n.t("Privacy Policy"), value: "") {
                            openLegal("https://skill-rank-ecru.vercel.app/privacy")
                        }
                        .accessibilityIdentifier("legal-privacy")
                        SettingsRow(label: L10n.choose("Apple Standard EULA", "Điều khoản Apple (EULA)"), value: "") {
                            openLegal("https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")
                        }
                        .accessibilityIdentifier("legal-eula")
                        SettingsRow(label: L10n.t("Support"), value: "") {
                            openLegal("https://skill-rank-ecru.vercel.app/support")
                        }
                        .accessibilityIdentifier("legal-support")
                        HStack {
                            Text(L10n.choose("Version", "Phiên bản")).srFont(.bodyLG)
                            Spacer()
                            Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—")
                                .srFont(.bodySM).foregroundStyle(Color.sr.textSecondary)
                        }
                        .padding(.horizontal, SR.Space.s16)
                        .frame(minHeight: 52)
                    }
                }
            }
            .padding(.horizontal, SR.Space.s20)
            .padding(.top, SR.Space.s8)
            .padding(.bottom, SR.Space.s20)
        }
        // Keep navigation reachable when long Settings sections are scrolled.
        .safeAreaInset(edge: .top, spacing: 0) {
            if let backTitle { SettingsBackBar(title: backTitle) { dismiss() } }
        }
        .background(Color.sr.bgCanvas)
        .toolbar(.hidden, for: .navigationBar)
        // Keep the native glass tab's scheme in sync even while this destination is pushed.
        .toolbarColorScheme(appearance == "system" ? nil : (appearance == "light" ? .light : .dark), for: .tabBar)
        .navigationDestination(isPresented: $showsFields) { YourFieldsView() }
        .navigationDestination(isPresented: $showsDailyUpdates) { DailyUpdatesView() }
        .task { await readNotificationStatus() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await readNotificationStatus() } }
        }
        .onChange(of: dailyBoardMinutes) { _, _ in Task { await DailyNotification.schedule() } }
        .alert(L10n.choose("Couldn’t open link", "Không mở được liên kết"), isPresented: $legalLinkFailed) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(L10n.choose("Try again when you’re connected.", "Thử lại khi có kết nối mạng."))
        }
        .sheet(isPresented: $pickingTime) {
            NotifyTimeSheet(minutes: $dailyBoardMinutes, textSize: dynamicTypeSize)
        }
    }

    /// "Design, Engineering"; không chọn gì thì "None".
    private var fieldsText: String {
        let names = SkillField.allCases.filter { selected.contains($0.rawValue) }.map { L10n.t($0.rawValue) }
        return names.isEmpty ? L10n.t("None") : names.joined(separator: ", ")
    }

    /// "3 of 4 skills": số skill đã lưu còn bật kiểm hằng ngày trên tổng số skill đã lưu.
    private var dailyUpdatesText: String {
        let total = saved.items.count
        guard total > 0 else { return L10n.t("No saved skills") }
        guard savedWatchOn else { return L10n.t("Off") }
        let on = SavedWatch.watchedKeys(saved.items.map(\.key), excluded: SavedWatch.decodeExcluded(excludedRaw)).count
        return L10n.choose("\(on) of \(total) skill\(total == 1 ? "" : "s")", "\(on) trên \(total) skill")
    }

    private var appearanceText: String {
        switch appearance {
        case "light": return L10n.t("Light")
        case "system": return L10n.t("System")
        default: return L10n.t("Dark")
        }
    }

    private var languageText: String {
        switch language {
        case "en": return "English"
        case "vi": return "Tiếng Việt"
        default: return L10n.t("System")
        }
    }

    private func openLegal(_ address: String) {
        guard let url = URL(string: address) else { legalLinkFailed = true; return }
        openURL(url) { accepted in
            if !accepted { legalLinkFailed = true }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        SettingsSection(title: title, content: content)
    }

    private var timeText: String {
        DailyNotification.label(dailyBoardMinutes)
    }

    private var notificationText: String {
        switch notificationsOn {
        case .some(true): return L10n.t("On")
        case .some(false): return L10n.t("Off")
        case .none: return ""
        }
    }

    private func readNotificationStatus() async {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        notificationsOn = (status == .authorized || status == .provisional || status == .ephemeral)
    }
}

/// "SkillRank/Field Option": chấm màu 8 trong ô 18, tên Body/LG, ô chọn 22 bo 6.
struct FieldOption: View {
    let field: SkillField
    let isSelected: Bool
    var showsDivider = true
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Circle().fill(field.color).frame(width: 8, height: 8).frame(width: 18, height: 18)
                Text(L10n.t(field.rawValue))
                    .srFont(.bodyLG)
                    .foregroundStyle(Color.sr.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ZStack {
                    if isSelected {
                        // Góc ô tick 3: thẻ bo 16, ô cách mép 13 (16 − 13), cho góc trong và góc ngoài đồng tâm.
                        RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Color.sr.accentEmber)
                        SRIcon(name: "teera-tick-02", size: 14).foregroundStyle(Color.sr.textInverse)
                            .transition(reduceMotion ? .opacity : .srIconSwap)
                    } else {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .strokeBorder(Color.sr.textSecondary, lineWidth: 1.5)
                    }
                }
                .frame(width: 22, height: 22)
                .animation(reduceMotion ? nil : .srIconSwap, value: isSelected)
            }
            .padding(.vertical, SR.Space.s12)
            .frame(minHeight: 48)
            .overlay(alignment: .bottom) {
                if showsDivider { Rectangle().fill(Color.sr.borderSubtle).frame(height: 1) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(L10n.t(field.rawValue))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

/// "SkillRank/Settings Row": nhãn Body/LG, giá trị chữ phụ, mũi tên 16, cao 52.
struct SettingsRow: View {
    let label: String
    let value: String
    var showsDivider = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: SR.Space.s8) {
                Text(label)
                    .srFont(.bodyLG)
                    .foregroundStyle(Color.sr.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(value)
                    .srFont(.bodyLG)
                    .foregroundStyle(Color.sr.textSecondary)
                SRIcon(name: "teera-arrow-right-01", size: 16)
                    .foregroundStyle(Color.sr.iconSecondary)
            }
            .padding(.leading, SR.Space.s16)
            .padding(.trailing, SR.Space.s12)
            .frame(minHeight: 52)
            .overlay(alignment: .bottom) {
                if showsDivider { Rectangle().fill(Color.sr.borderSubtle).frame(height: 1).padding(.leading, SR.Space.s16) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}

/// Dòng có công tắc, cùng khổ với Settings Row (cao 52, viền dưới thụt 16).
struct SettingsToggleRow: View {
    let label: String
    @Binding var isOn: Bool
    var showsDivider = true

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(label)
                .srFont(.bodyLG)
                .foregroundStyle(Color.sr.textPrimary)
        }
        .tint(Color.sr.accentEmber)
        .padding(.leading, SR.Space.s16)
        .padding(.trailing, SR.Space.s12)
        .frame(minHeight: 52)
        .overlay(alignment: .bottom) {
            if showsDivider { Rectangle().fill(Color.sr.borderSubtle).frame(height: 1).padding(.leading, SR.Space.s16) }
        }
        .sensoryFeedback(.selection, trigger: isOn)
    }
}

extension SkillField {
    var color: Color {
        switch self {
        case .design: return Color.sr.spaceViolet
        case .engineering: return Color.sr.spaceSky
        case .product: return Color.sr.spaceAmber
        case .data: return Color.sr.spaceMint
        case .writing: return Color.sr.spaceRose
        }
    }
}
