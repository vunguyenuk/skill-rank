import SwiftUI

/// Lần mở đầu (Figma 197:15124, 197:15141, 197:15159): giới thiệu, chọn lĩnh vực, bật thông báo.
struct OnboardingView: View {
    @Environment(BoardStore.self) private var store
    @AppStorage("selectedFields") private var selectedFieldsRaw = "Design,Engineering"
    @AppStorage("onboarded") private var onboarded = false
    @State private var step = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage(DailyNotification.minutesKey) private var dailyBoardMinutes = 8 * 60
    @State private var pickingTime = false

    var body: some View {
        Group {
            switch step {
            case 0: welcome
            case 1: fields
            default: notifications
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            Color.sr.bgCanvas.frame(height: 1)
                .background(Color.sr.bgCanvas, ignoresSafeAreaEdges: .top)
                .accessibilityHidden(true)
        }
        .background(Color.sr.bgCanvas)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: step)
    }

    // MARK: Giới thiệu

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: SR.Space.s20) {
                    HStack(spacing: SR.Space.s12) {
                        Text("SkillRank")
                            .srFont(.headingH2)
                            .foregroundStyle(Color.sr.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 0)
                        if !dynamicTypeSize.isAccessibilitySize {
                            Image("SharePixelStrip")
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 190, maxHeight: 58)
                                .accessibilityHidden(true)
                                .accessibilityIgnoresInvertColors()
                        }
                    }
                    Text(L10n.t("Discover trending agent skills every day in the fields you choose. See why each one is popular, how much room it takes up in Claude, and copy a prompt for Claude or Codex."))
                        .srFont(.bodyLG)
                        .foregroundStyle(Color.sr.textSecondary)
                    preview
                }
                .padding(.top, 34)
            }
            SRButton(title: L10n.t("Get Started")) { step = 1 }
                .padding(.bottom, SR.Space.s20)
        }
        .padding(.horizontal, SR.Space.s20)
    }

    /// Ba skill đầu của bảng thật hôm nay; chưa có bảng thì hiện ba dòng chờ.
    @ViewBuilder
    private var preview: some View {
        VStack(spacing: 0) {
            if let board = store.board {
                let top = Array(board.skills.prefix(3))
                ForEach(Array(top.enumerated()), id: \.element.id) { i, skill in
                    SkillRow(skill: skill, position: i + 1, showsDivider: i < top.count - 1, firstDay: board.firstDay, showsChange: false)
                }
            } else {
                ForEach(0..<3, id: \.self) { _ in SkillRowPlaceholder() }
            }
        }
        .padding(.horizontal, SR.Space.s16)
        .padding(.vertical, SR.Space.s4)
        .srCard()
        .allowsHitTesting(false)
        .accessibilityLabel(L10n.t("Preview of today’s board"))
    }

    // MARK: Bước 1: lĩnh vực

    private var selected: Set<String> {
        Set(selectedFieldsRaw.split(separator: ",").map(String.init).filter { !$0.isEmpty })
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: SR.Space.s20) {
                    BackButton(title: L10n.t("Welcome"), visibleTitle: L10n.choose("Back", "Quay lại")) { step = 0 }
                    stepHeader(L10n.t("STEP 1 OF 2"), title: L10n.t("What do you work on?"),
                               body: L10n.t("“For you” on Today puts these fields first. You can switch to All any time."))
                    VStack(spacing: 0) {
                        ForEach(Array(SkillField.allCases.enumerated()), id: \.element.id) { i, field in
                            FieldOption(field: field, isSelected: selected.contains(field.rawValue),
                                        showsDivider: i < SkillField.allCases.count - 1) { toggle(field) }
                        }
                    }
                    .padding(.horizontal, SR.Space.s16)
                    .padding(.vertical, SR.Space.s4)
                    .srCard()
                    Text(L10n.t("Pick as many as you like."))
                        .srFont(.bodySM)
                        .foregroundStyle(Color.sr.textTertiary)
                }
            }
            VStack(spacing: SR.Space.s8) {
                SRButton(title: L10n.t("Continue")) { step = 2 }
                SRButton(title: L10n.t("Skip"), style: .ghost) { selectedFieldsRaw = ""; step = 2 }
            }
            .padding(.bottom, SR.Space.s20)
        }
        .padding(.horizontal, SR.Space.s20)
    }

    private func toggle(_ field: SkillField) {
        var set = selected
        if set.contains(field.rawValue) { set.remove(field.rawValue) } else { set.insert(field.rawValue) }
        selectedFieldsRaw = SkillField.allCases.map(\.rawValue).filter(set.contains).joined(separator: ",")
        UISelectionFeedbackGenerator().selectionChanged()
    }

    // MARK: Bước 2: thông báo

    private var notifications: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
              VStack(alignment: .leading, spacing: SR.Space.s20) {
                BackButton(title: L10n.t("Fields"), visibleTitle: L10n.choose("Back", "Quay lại")) { step = 1 }
                stepHeader(L10n.t("STEP 2 OF 2"), title: L10n.t("Choose a notification time"),
                           body: L10n.t("Get an alert when a new skill enters the global Top 10. Delivery depends on iOS background refresh. Safety alerts for saved skills are optional in Settings."))
                NotificationPreview(minutes: dailyBoardMinutes)
                    .onAppear { dailyBoardMinutes = DailyNotification.clamped(dailyBoardMinutes) }
                SettingsRow(label: L10n.t("Notify me at"), value: DailyNotification.label(dailyBoardMinutes), showsDivider: false) {
                    pickingTime = true
                }
                .srCard()
                .accessibilityIdentifier("notify-time-row")
                if UIImage(named: "Illustration-DailyRanking") != nil {
                    Image("Illustration-DailyRanking")
                        .resizable().scaledToFit().frame(height: 220)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                        .accessibilityIgnoresInvertColors()
                } else {
                    Image(systemName: "bell.badge")
                        .font(.system(size: 80)).foregroundStyle(Color.sr.accentEmber)
                        .frame(maxWidth: .infinity, minHeight: 160)
                        .accessibilityHidden(true)
                }
              }
              .padding(.bottom, SR.Space.s20)
            }
            VStack(spacing: SR.Space.s8) {
                SRButton(title: L10n.t("Turn On Notifications")) {
                    Task {
                        _ = await DailyNotification.requestAndSchedule()
                        onboarded = true
                    }
                }
                SRButton(title: L10n.t("Not Now"), style: .ghost) { onboarded = true }
            }
            .padding(.bottom, SR.Space.s20)
        }
        .padding(.horizontal, SR.Space.s20)
        .sheet(isPresented: $pickingTime) {
            NotifyTimeSheet(minutes: $dailyBoardMinutes, textSize: dynamicTypeSize)
        }
    }

    private func stepHeader(_ step: String, title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: SR.Space.s20) {
            Text(step).srFont(.monoLabel).foregroundStyle(Color.sr.textTertiary)
            Group {
                if dynamicTypeSize > .large {
                    Text(title).srFont(.headingH2)
                } else {
                    ViewThatFits(in: .horizontal) {
                        Text(title).srFont(.headingH2).fixedSize(horizontal: true, vertical: false)
                        Text(title).srFont(.headingH3)
                    }
                }
            }
            .foregroundStyle(Color.sr.textPrimary)
            .accessibilityAddTraits(.isHeader)
            Text(body).srFont(.bodyMD).foregroundStyle(Color.sr.textSecondary)
        }
    }
}

/// Bản xem trước của thông báo lúc 8:00, kiểu thông báo của iPhone.
struct NotificationPreview: View {
    var minutes: Int = 8 * 60

    private var timeText: String {
        let d = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
        return SRDate.formatter(template: "j:mm", locale: L10n.locale).string(from: d)
    }

    var body: some View {
        HStack(alignment: .top, spacing: SR.Space.s12) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.sr.bgMuted)
                .frame(width: 38, height: 38)
                .overlay(SRIcon(name: "teera-sun-03-solid", size: 20).foregroundStyle(Color.sr.accentEmber))
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(L10n.t("New skill in the Top 10"))
                        .srFont(.labelMD).foregroundStyle(Color.sr.textPrimary)
                    Spacer(minLength: SR.Space.s8)
                    Text(timeText).srFont(.bodySM).foregroundStyle(Color.sr.textTertiary)
                }
                Text(L10n.t("Open SkillRank to see the latest ranking."))
                    .srFont(.bodySM).foregroundStyle(Color.sr.textSecondary)
            }
        }
        .padding(SR.Space.s12)
        .background(Color.sr.bgRaised, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.sr.borderDefault, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.t("Example notification: New skill in the Top 10. Open SkillRank to see the latest ranking."))
    }
}

/// Native, resizable sheet. Selecting a time edits a draft; only Done commits it.
/// "Sheet · Notify me at" (Figma 536:863, Vu duyệt 31/12): bánh xe giờ:phút của iPhone và nút "Save 8:00".
/// Giờ sớm nhất là lúc bảng mới ra (7:00 giờ Việt Nam, đổi sang giờ máy).
struct NotifyTimeSheet: View {
    @Binding var minutes: Int
    @Environment(\.dismiss) private var dismiss
    let textSize: DynamicTypeSize
    @State private var draft: Int

    init(minutes: Binding<Int>, textSize: DynamicTypeSize) {
        _minutes = minutes
        self.textSize = textSize
        _draft = State(initialValue: DailyNotification.clamped(minutes.wrappedValue))
    }

    private var earliest: Date {
        let m = DailyNotification.earliestAllowed()
        return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
    }

    private var latest: Date {
        Calendar.current.date(bySettingHour: 23, minute: 59, second: 0, of: Date()) ?? earliest
    }

    private var wheelDate: Binding<Date> {
        Binding(get: {
            Calendar.current.date(bySettingHour: draft / 60, minute: draft % 60, second: 0, of: Date()) ?? earliest
        }, set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            draft = DailyNotification.clamped((c.hour ?? 8) * 60 + (c.minute ?? 0))
        })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SR.Space.s16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: SR.Space.s4) {
                        Text(L10n.t("Notify me at"))
                            .srFont(.headingH3)
                            .foregroundStyle(Color.sr.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text(L10n.choose("The new board is ready at \(DailyNotification.label(DailyNotification.earliestAllowed()))",
                                         "Bảng mới có lúc \(DailyNotification.label(DailyNotification.earliestAllowed()))"))
                            .srFont(.bodyMD)
                            .foregroundStyle(Color.sr.textSecondary)
                    }
                    Spacer(minLength: SR.Space.s8)
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.sr.textSecondary)
                            .frame(width: 30, height: 30)
                            .background(Color.sr.bgSubtle, in: Circle())
                            .frame(width: SR.Size.controlLg, height: SR.Size.controlLg)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle())
                    .padding(.trailing, -7)
                    .accessibilityLabel(L10n.t("Close"))
                    .accessibilityIdentifier("notify-close")
                }
                // Bánh xe giờ của iPhone, 24 giờ như cách app ghi giờ ("8:00").
                DatePicker(L10n.t("Alert time"), selection: wheelDate, in: earliest...latest, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: L10n.resolved() == "vi" ? "vi_VN" : "en_GB"))
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("notify-wheel")
                SRButton(title: L10n.choose("Save \(DailyNotification.label(draft))", "Lưu \(DailyNotification.label(draft))"),
                         style: .primary, fullWidth: true) {
                    minutes = DailyNotification.clamped(draft)
                    dismiss()
                }
                .accessibilityIdentifier("notify-save")
            }
            .padding(.horizontal, SR.Space.s20)
            .padding(.top, SR.Space.s20)
            .padding(.bottom, SR.Space.s20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.sr.bgRaised)
        // Pass the caller's Dynamic Type into the separately hosted native sheet.
        .environment(\.dynamicTypeSize, textSize)
        .presentationDetents(textSize.isAccessibilitySize ? [.large] : [.medium])
        .presentationBackground(Color.sr.bgRaised)
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(SR.Radius.sheet)
    }
}
