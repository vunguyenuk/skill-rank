import SwiftUI

/// Lần mở đầu (Figma 197:15124, 197:15141, 197:15159): giới thiệu, chọn lĩnh vực, bật thông báo.
struct OnboardingView: View {
    @Environment(BoardStore.self) private var store
    @AppStorage("selectedFields") private var selectedFieldsRaw = "Design,Engineering"
    @AppStorage("onboarded") private var onboarded = false
    @State private var step = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
        .background(Color.sr.bgCanvas)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: step)
    }

    // MARK: Giới thiệu

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: SR.Space.s20) {
                    Text("SkillRank")
                        .srFont(.headingH2)
                        .foregroundStyle(Color.sr.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text("Discover trending agent skills every day in the fields you choose. See why each one is popular, how much room it takes up in Claude, and copy a prompt for Claude or Codex.")
                        .srFont(.bodyLG)
                        .foregroundStyle(Color.sr.textSecondary)
                    preview
                }
                .padding(.top, 34)
            }
            SRButton(title: "Get Started") { step = 1 }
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
                    SkillRow(skill: skill, position: i + 1, isTop: skill.rank == 1, showsDivider: i < top.count - 1, firstDay: board.firstDay, showsChange: false)
                }
            } else {
                ForEach(0..<3, id: \.self) { _ in SkillRowPlaceholder() }
            }
        }
        .padding(.horizontal, SR.Space.s16)
        .padding(.vertical, SR.Space.s4)
        .srCard()
        .allowsHitTesting(false)
        .accessibilityLabel("Preview of today’s board")
    }

    // MARK: Bước 1: lĩnh vực

    private var selected: Set<String> {
        Set(selectedFieldsRaw.split(separator: ",").map(String.init).filter { !$0.isEmpty })
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: SR.Space.s20) {
                    BackButton(title: "Back") { step = 0 }
                    stepHeader("STEP 1 OF 2", title: "What do you work on?",
                               body: "“For you” on Today puts these fields first. You can switch to All any time.")
                    VStack(spacing: 0) {
                        ForEach(Array(SkillField.allCases.enumerated()), id: \.element.id) { i, field in
                            FieldOption(field: field, isSelected: selected.contains(field.rawValue),
                                        showsDivider: i < SkillField.allCases.count - 1) { toggle(field) }
                        }
                    }
                    .padding(.horizontal, SR.Space.s16)
                    .padding(.vertical, SR.Space.s4)
                    .srCard()
                    Text("Pick as many as you like.")
                        .srFont(.bodySM)
                        .foregroundStyle(Color.sr.textTertiary)
                }
            }
            VStack(spacing: SR.Space.s8) {
                SRButton(title: "Continue") { step = 2 }
                SRButton(title: "Skip", style: .ghost) { selectedFieldsRaw = ""; step = 2 }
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
                BackButton(title: "Back") { step = 1 }
                stepHeader("STEP 2 OF 2", title: "Choose a notification time",
                           body: "Get an alert when a new skill enters the global Top 10. Delivery depends on iOS background refresh. Safety alerts for saved skills are optional in Settings.")
                NotificationPreview(minutes: dailyBoardMinutes)
                    .onAppear { dailyBoardMinutes = DailyNotification.clamped(dailyBoardMinutes) }
                SettingsRow(label: "Notify me at", value: DailyNotification.label(dailyBoardMinutes), showsDivider: false) {
                    pickingTime = true
                }
                .srCard()
                if UIImage(named: "Illustration-DailyRanking") != nil {
                    Image("Illustration-DailyRanking")
                        .resizable().scaledToFit().frame(height: 220)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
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
                SRButton(title: "Turn On Notifications") {
                    Task {
                        _ = await DailyNotification.requestAndSchedule()
                        onboarded = true
                    }
                }
                SRButton(title: "Not Now", style: .ghost) { onboarded = true }
            }
            .padding(.bottom, SR.Space.s20)
        }
        .padding(.horizontal, SR.Space.s20)
        .sheet(isPresented: $pickingTime) {
            NotifyTimeSheet(minutes: $dailyBoardMinutes)
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(SR.Radius.sheet)
                .presentationBackground(Color.sr.bgRaised)
        }
    }

    private func stepHeader(_ step: String, title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: SR.Space.s20) {
            Text(step).srFont(.monoLabel).foregroundStyle(Color.sr.textTertiary)
            Text(title).srFont(.headingH2).foregroundStyle(Color.sr.textPrimary).accessibilityAddTraits(.isHeader)
            Text(body).srFont(.bodyMD).foregroundStyle(Color.sr.textSecondary)
        }
    }
}

/// Bản xem trước của thông báo lúc 8:00, kiểu thông báo của iPhone.
struct NotificationPreview: View {
    var minutes: Int = 8 * 60

    private var timeText: String {
        let d = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "h:mm a"
        return f.string(from: d)
    }

    var body: some View {
        HStack(alignment: .top, spacing: SR.Space.s12) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.sr.bgMuted)
                .frame(width: 38, height: 38)
                .overlay(SRIcon(name: "teera-sun-03-solid", size: 20).foregroundStyle(Color.sr.accentEmber))
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Today’s SkillRank board is ready")
                        .srFont(.labelMD).foregroundStyle(Color.sr.textPrimary)
                    Spacer(minLength: SR.Space.s8)
                    Text(timeText).srFont(.bodySM).foregroundStyle(Color.sr.textTertiary)
                }
                Text("See what is new in the global Top 10.")
                    .srFont(.bodySM).foregroundStyle(Color.sr.textSecondary)
            }
        }
        .padding(SR.Space.s12)
        .background(Color.sr.bgRaised, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.sr.borderDefault, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Example notification: Today’s SkillRank board is ready")
    }
}

/// "Notify me at" (Figma 292:5803): 4 giờ chọn sẵn, giờ đang chọn có dấu tick, Done ở góc phải.
struct NotifyTimeSheet: View {
    @Binding var minutes: Int
    @Environment(\.dismiss) private var dismiss
    /// Giờ được chọn theo múi giờ của máy (chỉ từ lúc bảng hôm nay đã ra).
    private let options = DailyNotification.presets()
    @State private var choosingCustom = false

    var body: some View {
        VStack(alignment: .leading, spacing: SR.Space.s12) {
            ZStack(alignment: .top) {
                Capsule().fill(Color.sr.borderStrong).frame(width: 36, height: 5).padding(.top, 6)
                    .accessibilityHidden(true)
                HStack {
                    Spacer()
                    Button("Done") { dismiss() }
                        .srFont(.labelMD)
                        .foregroundStyle(Color.sr.textPrimary)
                        .frame(minHeight: SR.Size.controlLg)
                }
            }
            ScrollView {
              VStack(alignment: .leading, spacing: SR.Space.s12) {
               Text("Notify me at")
                .srFont(.titleLG)
                .foregroundStyle(Color.sr.textPrimary)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(options.enumerated()), id: \.element) { i, m in
                    Button {
                        UISelectionFeedbackGenerator().selectionChanged()
                        minutes = m
                    } label: {
                        HStack(spacing: SR.Space.s8) {
                            Text(DailyNotification.label(m))
                                .srFont(.bodyLG)
                                .foregroundStyle(Color.sr.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if m == DailyNotification.boardOutPreset() {
                                Text("When the board comes out")
                                    .srFont(.bodyMD)
                                    .foregroundStyle(Color.sr.textSecondary)
                            }
                            SRIcon(name: "teera-tick-02", size: 16)
                                .foregroundStyle(Color.sr.textSecondary)
                                .opacity(minutes == m ? 1 : 0)
                        }
                        .padding(.horizontal, SR.Space.s16)
                        .frame(minHeight: 52)
                        .overlay(alignment: .bottom) {
                            if i < options.count - 1 {
                                Rectangle().fill(Color.sr.borderSubtle).frame(height: 1).padding(.leading, SR.Space.s16)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityAddTraits(minutes == m ? [.isButton, .isSelected] : .isButton)
                }
            }
            .srCard()
            Text("You can change this later in Settings.")
                .srFont(.bodySM)
                .foregroundStyle(Color.sr.textSecondary)
            SettingsRow(label: "Custom time", value: options.contains(minutes) ? "" : DailyNotification.label(minutes), showsDivider: false) {
                choosingCustom = true
            }.srCard()
              }
            }
        }
        .padding(.horizontal, SR.Space.s20)
        .sheet(isPresented: $choosingCustom) {
            TimePickerSheet(minutes: $minutes)
                .presentationDetents([.large])
                .presentationBackground(Color.sr.bgRaised)
        }
    }
}
