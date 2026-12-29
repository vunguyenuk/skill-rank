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
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        if dynamicTypeSize <= .large {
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
                        .fixedSize(horizontal: false, vertical: true)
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
        // This is a read-only preview, but its real skill labels remain accessible.
        .accessibilityElement(children: .contain)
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
            Text(step)
                .font(.system(.caption, design: .monospaced))
                .tracking(0.4)
                .foregroundStyle(Color.sr.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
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
struct NotifyTimeSheet: View {
    @Binding var minutes: Int
    @Environment(\.dismiss) private var dismiss
    let textSize: DynamicTypeSize
    @State private var draft: Int
    @State private var choosingCustom: Bool
    @State private var detent: PresentationDetent
    private let options = DailyNotification.presets()

    init(minutes: Binding<Int>, textSize: DynamicTypeSize) {
        _minutes = minutes
        self.textSize = textSize
        let initial = DailyNotification.clamped(minutes.wrappedValue)
        let custom = !DailyNotification.presets().contains(initial)
        _draft = State(initialValue: initial)
        _choosingCustom = State(initialValue: custom)
        _detent = State(initialValue: (textSize.isAccessibilitySize || custom) ? .large : .medium)
    }

    private func presetSubtitle(_ minute: Int) -> String? {
        if minute == DailyNotification.boardOutPreset() {
            return L10n.t("When the board comes out")
        }
        if minute == options.first && DailyNotification.boardOutPreset() == nil {
            return L10n.choose("Suggested time", "Giờ gợi ý")
        }
        return nil
    }

    private var earliest: Date {
        let m = DailyNotification.earliestAllowed()
        return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
    }

    private var latest: Date {
        Calendar.current.date(bySettingHour: 23, minute: 59, second: 0, of: Date()) ?? earliest
    }

    private var customDate: Binding<Date> {
        Binding(get: {
            Calendar.current.date(bySettingHour: draft / 60, minute: draft % 60, second: 0, of: Date()) ?? earliest
        }, set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            draft = DailyNotification.clamped((c.hour ?? 8) * 60 + (c.minute ?? 0))
        })
    }

    private var presetDivider: some View {
        Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
            .padding(.horizontal, SR.Space.s16)
            .accessibilityHidden(true)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SR.Space.s12) {
                  VStack(spacing: 0) {
                    ForEach(options, id: \.self) { m in
                        Button {
                            choosingCustom = false
                            draft = m
                        } label: {
                            HStack(spacing: SR.Space.s12) {
                                // Figma 292:5817: time leading, explanation trailing,
                                // trailing checkmark aligned independently. Wrap for large text.
                                ViewThatFits(in: .horizontal) {
                                    HStack(spacing: SR.Space.s12) {
                                        Text(DailyNotification.label(m)).srFont(.bodyLG).foregroundStyle(.primary)
                                            .fixedSize(horizontal: true, vertical: false)
                                        Spacer(minLength: 8)
                                        if let subtitle = presetSubtitle(m) {
                                            Text(subtitle)
                                                .srFont(.bodySM).foregroundStyle(.secondary)
                                                .fixedSize(horizontal: true, vertical: false)
                                        }
                                    }
                                    VStack(alignment: .leading, spacing: SR.Space.s4) {
                                        Text(DailyNotification.label(m)).srFont(.bodyLG).foregroundStyle(.primary)
                                        if let subtitle = presetSubtitle(m) {
                                            Text(subtitle)
                                                .srFont(.bodySM).foregroundStyle(.secondary)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.sr.accentEmberText)
                                    .opacity(!choosingCustom && draft == m ? 1 : 0)
                                    .accessibilityHidden(true)
                            }
                            .frame(minHeight: 44)
                            .padding(.horizontal, SR.Space.s16)
                            .padding(.vertical, SR.Space.s4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityIdentifier("notify-preset-\(m)")
                        .accessibilityAddTraits(!choosingCustom && draft == m ? .isSelected : [])
                        presetDivider
                    }
                    Button {
                        choosingCustom = true
                        detent = .large
                    } label: {
                        HStack {
                            ViewThatFits(in: .horizontal) {
                                HStack {
                                    Text(L10n.t("Custom time")).srFont(.bodyLG).foregroundStyle(.primary)
                                    Spacer(minLength: 8)
                                    if choosingCustom {
                                        Text(DailyNotification.label(draft)).srFont(.bodyLG).foregroundStyle(.secondary)
                                    }
                                }
                                VStack(alignment: .leading) {
                                    Text(L10n.t("Custom time")).srFont(.bodyLG).foregroundStyle(.primary)
                                    if choosingCustom {
                                        Text(DailyNotification.label(draft)).srFont(.bodyLG).foregroundStyle(.secondary)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            if choosingCustom {
                                Image(systemName: "checkmark").foregroundStyle(Color.sr.accentEmberText)
                                    .accessibilityHidden(true)
                            } else {
                                Image(systemName: "chevron.down").foregroundStyle(.secondary)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(minHeight: 44)
                        .padding(.horizontal, SR.Space.s16)
                        .padding(.vertical, SR.Space.s4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityIdentifier("notify-custom")
                    .accessibilityAddTraits(choosingCustom ? .isSelected : [])
                    if choosingCustom {
                        presetDivider
                        DatePicker(L10n.t("Custom alert time"), selection: customDate, in: earliest...latest, displayedComponents: .hourAndMinute)
                            .datePickerStyle(.wheel)
                            .labelsHidden()
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, SR.Space.s8)
                            .accessibilityIdentifier("notify-wheel")
                    }
                  }
                  // One true rounded outline around the selectable rows and native wheel.
                  // Keep the platform sheet/toolbar/detents; don't fake the system chrome.
                  .background(Color.sr.bgRaised, in: RoundedRectangle(cornerRadius: SR.Radius.xl))
                  .overlay {
                      RoundedRectangle(cornerRadius: SR.Radius.xl)
                          .strokeBorder(Color.sr.borderDefault, lineWidth: 1)
                          .allowsHitTesting(false)
                          .accessibilityHidden(true)
                  }
                  Text(L10n.t("You can change this later in Settings."))
                      .srFont(.bodySM)
                      .foregroundStyle(Color.sr.textTertiary)
                }
                .padding(.horizontal, SR.Space.s20)
                .padding(.top, SR.Space.s12)
                .padding(.bottom, SR.Space.s20)
            }
            .background(Color.sr.bgRaised)
            .navigationTitle(L10n.t("Notify me at"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("Done")) {
                        minutes = DailyNotification.clamped(draft)
                        dismiss()
                    }.fontWeight(.semibold)
                }
            }
            .tint(Color.sr.accentEmberText)
        }
        // The system owns the font size; the caller's size only selects detents.
        .presentationDetents(textSize.isAccessibilitySize ? [.large] : [.medium, .large], selection: $detent)
        .presentationBackground(Color.sr.bgRaised)
        .presentationDragIndicator(.visible)
        .onChange(of: textSize) { _, size in
            if size.isAccessibilitySize { detent = .large }
        }
    }
}
