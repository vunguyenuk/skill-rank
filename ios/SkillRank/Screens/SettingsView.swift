import SwiftUI
import UserNotifications

/// Màn Settings (Figma 197:15262): chọn lĩnh vực cho "For you", giờ nhận bảng, trạng thái thông báo.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage("selectedFields") private var selectedFieldsRaw = "Design,Engineering"
    /// Giờ nhận bảng, tính bằng phút từ 0:00 giờ máy. Mặc định 8:00 như Figma.
    @AppStorage("dailyBoardMinutes") private var dailyBoardMinutes = 8 * 60
    /// Báo khi skill đã lưu có kết quả kiểm an toàn mới là warn hoặc fail (SavedWatch).
    @AppStorage(SavedWatch.enabledKey) private var savedWatchOn = true
    @State private var notificationsOn: Bool?
    @State private var pickingTime = false
    @AppStorage("appearance") private var appearance = "dark"
    @AppStorage(L10n.key) private var language = "system"
    @State private var legalLinkFailed = false
    @State private var scrollPosition = ScrollPosition(idType: String.self)

    private var selected: Set<String> {
        Set(selectedFieldsRaw.split(separator: ",").map(String.init).filter { !$0.isEmpty })
    }

    var body: some View {
        VStack(spacing: 0) {
            BackButton(title: L10n.t("Today")) { dismiss() }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, SR.Space.s20 - 4)
                .padding(.top, SR.Space.s8)
                .padding(.bottom, SR.Space.s8)
                .background(Color.sr.bgCanvas, ignoresSafeAreaEdges: .top)
            SRTabScrollViewport {
                ScrollView {
                    // Mount complete sections as they enter the native scrolling
                    // viewport, retaining each section's semantic scroll identity.
                    LazyVStack(alignment: .leading, spacing: SR.Space.s16) {
                        ScreenHeader(title: L10n.t("Settings"))
                            .id("settings-title")

                        section(L10n.t("YOUR FIELDS"), footnote: L10n.choose("\"For you\" on Today puts these fields first.", "Mục Dành cho bạn ưu tiên những lĩnh vực này.")) {
                            VStack(spacing: 0) {
                                ForEach(Array(SkillField.allCases.enumerated()), id: \.element.id) { index, field in
                                    FieldOption(field: field,
                                                isSelected: selected.contains(field.rawValue),
                                                showsDivider: index < SkillField.allCases.count - 1,
                                                compact: true) {
                                        toggle(field)
                                    }
                                }
                            }
                            .padding(.leading, SR.Space.s16)
                            .padding(.trailing, SR.Space.s12)
                        }
                        .id("settings-fields")

                        section(L10n.t("NOTIFICATIONS"), footnote: L10n.t("Safety alerts report Warn or Fail found during daily checks of recently ranked skills. They aren't continuous monitoring, and delivery depends on iOS. Manage notification permission in iPhone Settings.")) {
                            VStack(spacing: 0) {
                                SettingsRow(label: L10n.t("Preferred alert time"), value: timeText) { pickingTime = true }
                                    .accessibilityIdentifier("notify-time-row")
                                SettingsToggleRow(label: L10n.t("Safety alerts for saved skills"), isOn: $savedWatchOn)
                                SettingsRow(label: L10n.t("Notifications"), value: notificationText, showsDivider: false) {
                                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                                        UIApplication.shared.open(url)
                                    }
                                }
                            }
                        }
                        .id("settings-notifications")

                        section(L10n.t("APPEARANCE"), footnote: L10n.t("Choose how SkillRank looks.")) {
                            settingValueLayout {
                                SRViewportText(text: L10n.t("Appearance"), role: .body,
                                               foreground: Color.sr.textPrimary, surface: Color.sr.bgRaised)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Picker(L10n.t("Appearance"), selection: $appearance) {
                                    Text(L10n.t("System")).tag("system")
                                    Text(L10n.t("Light")).tag("light")
                                    Text(L10n.t("Dark")).tag("dark")
                                }
                                .pickerStyle(.menu)
                                .labelsHidden()
                                .frame(minHeight: 44)
                                .accessibilityLabel(L10n.t("Appearance"))
                                .accessibilityIdentifier("appearance-picker")
                                .tint(Color.sr.textSecondary)
                            }
                            .padding(.vertical, dynamicTypeSize > .large ? SR.Space.s8 : 0)
                            .frame(minHeight: 52)
                            .padding(.horizontal, SR.Space.s16)
                        }
                        .id("settings-appearance")

                        section(L10n.choose("LANGUAGE", "NGÔN NGỮ"), footnote: L10n.choose("Changing language returns you to Today. Skill names and source descriptions remain in their original language.", "Đổi ngôn ngữ sẽ trở về Hôm nay. Tên skill và mô tả từ nguồn giữ nguyên ngôn ngữ gốc.")) {
                            settingValueLayout {
                                SRViewportText(text: L10n.choose("Language", "Ngôn ngữ"), role: .body,
                                               foreground: Color.sr.textPrimary, surface: Color.sr.bgRaised)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Picker(L10n.choose("Language", "Ngôn ngữ"), selection: $language) {
                                    Text(L10n.t("System")).tag("system")
                                    Text("English").tag("en")
                                    Text("Tiếng Việt").tag("vi")
                                }
                                .pickerStyle(.menu)
                                .labelsHidden()
                                .frame(minHeight: 44)
                                .accessibilityLabel(L10n.choose("Language", "Ngôn ngữ"))
                                .accessibilityIdentifier("language-picker")
                                .tint(Color.sr.textSecondary)
                            }
                            .padding(.vertical, dynamicTypeSize > .large ? SR.Space.s8 : 0)
                            .frame(minHeight: 52)
                            .padding(.horizontal, SR.Space.s16)
                        }
                        .id("settings-language")

                        section(L10n.choose("LEGAL & SUPPORT", "PHÁP LÝ & HỖ TRỢ"), footnote: L10n.choose("Policies and support open in your browser. Source and safety information is in each skill’s details.", "Chính sách và hỗ trợ mở trong trình duyệt. Thông tin nguồn và an toàn nằm trong chi tiết skill.")) {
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
                                settingValueLayout {
                                    SRViewportText(text: L10n.choose("Version", "Phiên bản"), role: .body,
                                                   foreground: Color.sr.textPrimary, surface: Color.sr.bgRaised)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—")
                                        .srSemanticFont(.bodyLG).foregroundStyle(Color.sr.textSecondary)
                                }
                                .padding(.horizontal, SR.Space.s16)
                                .frame(minHeight: 52)
                            }
                        }
                        .id("settings-legal")
                    }
                    .scrollTargetLayout()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, SR.Space.s8)
                    .padding(.bottom, SR.Space.s20)
                }
                .contentMargins(.horizontal, SR.Space.s20, for: .scrollContent)
                .scrollPosition($scrollPosition, anchor: .center)
            }
        }
        .background(Color.sr.bgCanvas)
        .toolbar(.hidden, for: .navigationBar)
        // Keep the native glass tab's scheme in sync even while this destination is pushed.
        .toolbarColorScheme(appearance == "system" ? nil : (appearance == "light" ? .light : .dark), for: .tabBar)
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

    private func openLegal(_ address: String) {
        guard let url = URL(string: address) else { legalLinkFailed = true; return }
        openURL(url) { accepted in
            if !accepted { legalLinkFailed = true }
        }
    }

    // Preserve the same native picker and text identities at each content size.
    // Accessibility categories get full-width multiline rows instead of label
    // compression against a trailing menu.
    private var settingValueLayout: AnyLayout {
        dynamicTypeSize > .large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: SR.Space.s4))
            : AnyLayout(HStackLayout(alignment: .center, spacing: SR.Space.s8))
    }

    private func section<Content: View>(_ title: String, footnote: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: SR.Space.s8) {
            SRViewportText(text: title, role: .section,
                           foreground: Color.sr.textSecondary, surface: Color.sr.bgCanvas,
                           isHeader: true)
            content().srCard()
            SRViewportText(text: footnote, role: .body,
                           foreground: Color.sr.textSecondary, surface: Color.sr.bgCanvas)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        // Keep the heading, controls and explanatory text in one navigable
        // semantic section. All actual child elements remain present.
        .accessibilityElement(children: .contain)
    }

    private func toggle(_ field: SkillField) {
        var set = selected
        if set.contains(field.rawValue) { set.remove(field.rawValue) } else { set.insert(field.rawValue) }
        // Giữ thứ tự cố định theo danh sách lĩnh vực.
        selectedFieldsRaw = SkillField.allCases.map(\.rawValue).filter(set.contains).joined(separator: ",")
        UISelectionFeedbackGenerator().selectionChanged()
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

/// "SkillRank/Field Option": chấm màu 8 trong ô 18, tên Body/LG, ô chọn 22 bo 3.
struct FieldOption: View {
    let field: SkillField
    let isSelected: Bool
    var showsDivider = true
    var compact = false
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            Button(action: action) {
                HStack(spacing: 10) {
                    Circle().fill(field.color).frame(width: 8, height: 8).frame(width: 18, height: 18)
                        .accessibilityHidden(true)
                    Text(L10n.t(field.rawValue))
                        .srSemanticFont(.bodyLG)
                        .fontWeight(.medium)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(Color.sr.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ZStack {
                        if isSelected {
                            // Góc ô tick 3: thẻ bo 16, ô cách mép 13 (16 − 13), cho góc trong và góc ngoài đồng tâm.
                            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Color.sr.fieldSelectionFill)
                            SRIcon(name: "teera-tick-02", size: 14).foregroundStyle(Color.black)
                                .accessibilityHidden(true)
                                .transition(reduceMotion ? .opacity : .srIconSwap)
                        } else {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .strokeBorder(Color.sr.textSecondary, lineWidth: 1.5)
                        }
                    }
                    .frame(width: 22, height: 22)
                    .animation(reduceMotion ? nil : .srIconSwap, value: isSelected)
                }
                .padding(.vertical, compact ? SR.Space.s8 : SR.Space.s12)
                .frame(minHeight: compact ? SR.Size.controlLg : 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(L10n.t(field.rawValue))
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            // Keep the decorative low-contrast separator outside the button's
            // accessibility/hit bounds, not part of the label contrast audit.
            if showsDivider {
                Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// "SkillRank/Settings Row": nhãn Body/LG, giá trị chữ phụ, mũi tên 16, cao 52.
struct SettingsRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let label: String
    let value: String
    var showsDivider = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: SR.Space.s8) {
                let layout = dynamicTypeSize > .large
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: SR.Space.s4))
                    : AnyLayout(HStackLayout(alignment: .center, spacing: SR.Space.s8))
                layout {
                    Text(label).srSemanticFont(.bodyLG).foregroundStyle(Color.sr.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if !value.isEmpty {
                        Text(value).srSemanticFont(.bodyLG).foregroundStyle(Color.sr.textSecondary)
                    }
                }
                SRIcon(name: "teera-arrow-right-01", size: 16)
                    .foregroundStyle(Color.sr.iconSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, SR.Space.s8)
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
                .srSemanticFont(.bodyLG)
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
