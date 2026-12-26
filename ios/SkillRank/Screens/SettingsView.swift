import SwiftUI
import UserNotifications

/// Màn Settings (Figma 197:15262): chọn lĩnh vực cho "For you", giờ nhận bảng, trạng thái thông báo.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("selectedFields") private var selectedFieldsRaw = "Design,Engineering"
    /// Giờ nhận bảng, tính bằng phút từ 0:00 giờ máy. Mặc định 8:00 như Figma.
    @AppStorage("dailyBoardMinutes") private var dailyBoardMinutes = 8 * 60
    /// Báo khi skill đã lưu có kết quả kiểm an toàn mới là warn hoặc fail (SavedWatch).
    @AppStorage(SavedWatch.enabledKey) private var savedWatchOn = true
    @State private var notificationsOn: Bool?
    @State private var pickingTime = false
    @AppStorage("appearance") private var appearance = "dark"

    private var selected: Set<String> {
        Set(selectedFieldsRaw.split(separator: ",").map(String.init).filter { !$0.isEmpty })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                BackButton(title: "Today") { dismiss() }
                    .padding(.leading, -4)
                ScreenHeader(title: "Settings")

                section("YOUR FIELDS", footnote: "\"For you\" on Today puts these fields first.") {
                    VStack(spacing: 0) {
                        ForEach(Array(SkillField.allCases.enumerated()), id: \.element.id) { index, field in
                            FieldOption(field: field,
                                        isSelected: selected.contains(field.rawValue),
                                        showsDivider: index < SkillField.allCases.count - 1) {
                                toggle(field)
                            }
                        }
                    }
                    .padding(.leading, SR.Space.s16)
                    .padding(.trailing, SR.Space.s12)
                }

                section("NOTIFICATIONS", footnote: "Safety alerts report Warn or Fail found during daily checks of recently ranked skills. They aren't continuous monitoring, and delivery depends on iOS. Manage notification permission in iPhone Settings.") {
                    VStack(spacing: 0) {
                        SettingsRow(label: "Preferred alert time", value: timeText) { pickingTime = true }
                        SettingsToggleRow(label: "Safety alerts for saved skills", isOn: $savedWatchOn)
                        SettingsRow(label: "Notifications", value: notificationText, showsDivider: false) {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                    }
                }

                section("APPEARANCE", footnote: "Choose how SkillRank looks.") {
                    HStack {
                        Text("Appearance").srFont(.bodyLG).foregroundStyle(Color.sr.textPrimary)
                        Spacer()
                        Picker("Appearance", selection: $appearance) {
                            Text("System").tag("system")
                            Text("Light").tag("light")
                            Text("Dark").tag("dark")
                        }
                        .pickerStyle(.menu)
                        .tint(Color.sr.textSecondary)
                    }
                    .frame(minHeight: 52)
                    .padding(.horizontal, SR.Space.s16)
                }

                section("ABOUT", footnote: "Read how SkillRank handles data or get help.") {
                    VStack(spacing: 0) {
                        SettingsRow(label: "Privacy Policy", value: "") {
                            if let url = URL(string: "https://skill-rank-ecru.vercel.app/privacy") { openURL(url) }
                        }
                        SettingsRow(label: "Support", value: "", showsDivider: false) {
                            if let url = URL(string: "https://skill-rank-ecru.vercel.app/support") { openURL(url) }
                        }
                    }
                }
            }
            .padding(.horizontal, SR.Space.s20)
            .padding(.top, SR.Space.s8)
            .padding(.bottom, SR.Space.s20)
        }
        .background(Color.sr.bgCanvas)
        .toolbar(.hidden, for: .navigationBar)
        .task { await readNotificationStatus() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await readNotificationStatus() } }
        }
        .onChange(of: dailyBoardMinutes) { _, _ in Task { await DailyNotification.schedule() } }
        .sheet(isPresented: $pickingTime) {
            NotifyTimeSheet(minutes: $dailyBoardMinutes)
                .presentationDetents([.large])
                .presentationBackground(Color.sr.bgRaised)
        }
    }

    private func section<Content: View>(_ title: String, footnote: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: SR.Space.s8) {
            Text(title)
                .srFont(.monoLabel)
                .foregroundStyle(Color.sr.textTertiary)
                .accessibilityAddTraits(.isHeader)
            content().srCard()
            Text(footnote)
                .srFont(.bodySM)
                .foregroundStyle(Color.sr.textSecondary)
        }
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
        case .some(true): return "On"
        case .some(false): return "Off"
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

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Circle().fill(field.color).frame(width: 8, height: 8).frame(width: 18, height: 18)
                Text(field.rawValue)
                    .srFont(.bodyLG)
                    .foregroundStyle(Color.sr.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ZStack {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.sr.accentEmber)
                        SRIcon(name: "teera-tick-02", size: 14).foregroundStyle(Color.sr.textInverse)
                    } else {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(Color.sr.textSecondary, lineWidth: 1.5)
                    }
                }
                .frame(width: 22, height: 22)
            }
            .padding(.vertical, SR.Space.s12)
            .frame(minHeight: 48)
            .overlay(alignment: .bottom) {
                if showsDivider { Rectangle().fill(Color.sr.borderSubtle).frame(height: 1) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(field.rawValue)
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

/// Bánh xe chọn giờ cho dòng "Daily board at".
struct TimePickerSheet: View {
    @Binding var minutes: Int
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()

    /// Sớm nhất là lúc bảng hôm nay đã ra, tính theo múi giờ của máy (Việt Nam 7:15, Nhật 9:15).
    private var earliestToday: Date {
        let m = DailyNotification.earliestAllowed()
        return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
    }

    var body: some View {
        VStack(spacing: SR.Space.s12) {
            HStack {
                Text("Daily board at").srFont(.titleMD).foregroundStyle(Color.sr.textPrimary)
                Spacer()
                Button("Done") {
                    let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                    minutes = DailyNotification.clamped((c.hour ?? 8) * 60 + (c.minute ?? 0))
                    dismiss()
                }
                .srFont(.titleMD)
                .foregroundStyle(Color.sr.accentEmberText)
                .frame(minHeight: SR.Size.controlLg)
            }
            DatePicker("Time", selection: $date, in: earliestToday...(Calendar.current.date(bySettingHour: 23, minute: 59, second: 0, of: Date()) ?? earliestToday), displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
        }
        .padding(.horizontal, SR.Space.s20)
        .padding(.top, SR.Space.s12)
        .onAppear {
            date = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
        }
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
