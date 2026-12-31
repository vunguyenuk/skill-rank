import SwiftUI

/// Trang "Your fields" (Figma 495:9784): chọn lĩnh vực cho nút For you ở Today.
struct YourFieldsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("selectedFields") private var selectedFieldsRaw = "Design,Engineering"
    @AppStorage("appearance") private var appearance = "dark"

    private var selected: Set<String> {
        Set(selectedFieldsRaw.split(separator: ",").map(String.init).filter { !$0.isEmpty })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ScreenHeader(title: L10n.t("Your fields"))
                SettingsSection(title: nil, footnote: L10n.choose("\"For you\" on Today puts these fields first.", "Mục Dành cho bạn ưu tiên những lĩnh vực này.")) {
                    // Figma 495:9784 (31/12): công tắc như trang Daily updates.
                    VStack(spacing: 0) {
                        ForEach(Array(SkillField.allCases.enumerated()), id: \.element.id) { index, field in
                            FieldToggleRow(field: field, isOn: binding(for: field),
                                           showsDivider: index < SkillField.allCases.count - 1)
                        }
                    }
                }
            }
            .padding(.horizontal, SR.Space.s20)
            .padding(.top, SR.Space.s8)
            .padding(.bottom, SR.Space.s20)
        }
        .safeAreaInset(edge: .top, spacing: 0) { SettingsBackBar(title: L10n.t("Settings")) { dismiss() } }
        .background(Color.sr.bgCanvas)
        .toolbar(.hidden, for: .navigationBar)
        .toolbarColorScheme(appearance == "system" ? nil : (appearance == "light" ? .light : .dark), for: .tabBar)
    }

    private func binding(for field: SkillField) -> Binding<Bool> {
        Binding {
            selected.contains(field.rawValue)
        } set: { on in
            var set = selected
            if on { set.insert(field.rawValue) } else { set.remove(field.rawValue) }
            // Giữ thứ tự cố định theo danh sách lĩnh vực.
            selectedFieldsRaw = SkillField.allCases.map(\.rawValue).filter(set.contains).joined(separator: ",")
        }
    }
}

/// Trang "Daily updates" (Figma 491:10287): công tắc chung và một công tắc cho từng skill đã lưu.
/// Thứ app làm thật mỗi ngày với skill đã lưu là xem kết quả kiểm an toàn trên bảng mới (SavedWatch);
/// bộ gom chưa ghi phiên bản skill nên chưa báo được bản mới, và chữ dưới trang nói đúng điều đó.
struct DailyUpdatesView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SavedSkills.self) private var saved
    @AppStorage(SavedWatch.enabledKey) private var savedWatchOn = true
    @AppStorage(SavedWatch.excludedKey) private var excludedRaw = ""
    @AppStorage("appearance") private var appearance = "dark"

    private var excluded: Set<String> { SavedWatch.decodeExcluded(excludedRaw) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ScreenHeader(title: L10n.t("Daily updates"))
                SettingsSection(title: nil, footnote: L10n.t("SkillRank checks the skills you turn on when each morning’s board comes out, and alerts you if a safety check now says Warn or Fail. It isn’t continuous monitoring, and delivery depends on iOS.")) {
                    VStack(spacing: 0) {
                        SettingsToggleRow(label: L10n.t("Update saved skills every day"), isOn: $savedWatchOn,
                                          showsDivider: !saved.items.isEmpty)
                            .accessibilityIdentifier("daily-updates-master")
                        ForEach(Array(saved.items.enumerated()), id: \.element.id) { index, item in
                            SettingsToggleRow(label: item.name, isOn: binding(for: item.key),
                                              showsDivider: index < saved.items.count - 1)
                                .disabled(!savedWatchOn)
                                .opacity(savedWatchOn ? 1 : 0.5)
                                .accessibilityIdentifier("daily-updates-\(item.key)")
                        }
                    }
                }
                if saved.items.isEmpty {
                    Text(L10n.t("Save a skill and it appears here."))
                        .srFont(.bodyMD)
                        .foregroundStyle(Color.sr.textSecondary)
                }
            }
            .padding(.horizontal, SR.Space.s20)
            .padding(.top, SR.Space.s8)
            .padding(.bottom, SR.Space.s20)
        }
        .safeAreaInset(edge: .top, spacing: 0) { SettingsBackBar(title: L10n.t("Settings")) { dismiss() } }
        .background(Color.sr.bgCanvas)
        .toolbar(.hidden, for: .navigationBar)
        .toolbarColorScheme(appearance == "system" ? nil : (appearance == "light" ? .light : .dark), for: .tabBar)
    }

    private func binding(for key: String) -> Binding<Bool> {
        Binding {
            !excluded.contains(key)
        } set: { on in
            var set = excluded
            if on { set.remove(key) } else { set.insert(key) }
            excludedRaw = SavedWatch.encodeExcluded(set)
        }
    }
}

/// Dòng lĩnh vực có công tắc: chấm màu, tên, công tắc; cùng khổ với Settings Row.
struct FieldToggleRow: View {
    let field: SkillField
    @Binding var isOn: Bool
    var showsDivider = true

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: SR.Space.s12) {
                Circle().fill(field.color).frame(width: 8, height: 8).accessibilityHidden(true)
                Text(L10n.t(field.rawValue))
                    .srFont(.bodyLG)
                    .foregroundStyle(Color.sr.textPrimary)
            }
        }
        .tint(Color.sr.accentEmber)
        .padding(.leading, SR.Space.s16)
        .padding(.trailing, SR.Space.s12)
        .frame(minHeight: 52)
        .overlay(alignment: .bottom) {
            if showsDivider { Rectangle().fill(Color.sr.borderSubtle).frame(height: 1).padding(.leading, SR.Space.s16) }
        }
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityIdentifier("field-toggle-\(field.rawValue)")
    }
}

/// Nhóm của Settings: nhãn mono viết hoa (tùy chọn), thẻ, chữ chú thích (tùy chọn).
struct SettingsSection<Content: View>: View {
    let title: String?
    var footnote: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: SR.Space.s8) {
            if let title {
                Text(title)
                    .srFont(.monoLabel)
                    .foregroundStyle(Color.sr.textTertiary)
                    .accessibilityAddTraits(.isHeader)
            }
            content.srCard()
            if let footnote {
                Text(footnote)
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textSecondary)
            }
        }
    }
}

/// Nút quay lại dính trên đầu các trang Settings.
struct SettingsBackBar: View {
    let title: String
    let action: () -> Void

    var body: some View {
        BackButton(title: title, action: action)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SR.Space.s20 - 4)
            .padding(.top, SR.Space.s8)
            .padding(.bottom, SR.Space.s8)
            .background(Color.sr.bgCanvas, ignoresSafeAreaEdges: .top)
    }
}

/// Dòng Settings mở trình chọn của iPhone (Appearance, Language), cùng khổ với Settings Row.
struct SettingsMenuRow<Options: View>: View {
    let label: String
    let value: String
    var showsDivider = true
    @ViewBuilder var options: Options

    var body: some View {
        Menu {
            options
        } label: {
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
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}
