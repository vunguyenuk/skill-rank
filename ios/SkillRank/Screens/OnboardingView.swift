import SwiftUI

/// Lần mở đầu (Figma 197:15124, 197:15141, 197:15159): giới thiệu, chọn lĩnh vực, bật thông báo.
struct OnboardingView: View {
    @Environment(BoardStore.self) private var store
    @AppStorage("selectedFields") private var selectedFieldsRaw = "Design,Engineering"
    @AppStorage("onboarded") private var onboarded = false
    @State private var step = 0

    var body: some View {
        Group {
            switch step {
            case 0: welcome
            case 1: fields
            default: notifications
            }
        }
        .background(Color.sr.bgCanvas)
        .animation(.easeOut(duration: 0.2), value: step)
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
                    Text("Every morning at 8:00, the few agent skills worth trying for your field. See why each one is popular, how much room it takes up in Claude, and copy a prompt to install it in Claude or Codex.")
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
                BoardColumnLabel()
                ForEach(Array(top.enumerated()), id: \.element.id) { i, skill in
                    SkillRow(skill: skill, position: i + 1, isTop: skill.rank == 1, showsDivider: i < top.count - 1, firstDay: board.firstDay)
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
                SRButton(title: "Skip", style: .ghost) { step = 2 }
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
            VStack(alignment: .leading, spacing: SR.Space.s20) {
                stepHeader("STEP 2 OF 2", title: "Get the board at 8:00",
                           body: "One notification a day when the new board is ready. Nothing else.")
                NotificationPreview()
            }
            Spacer(minLength: SR.Space.s20)
            if UIImage(named: "Illustration-Smartwatch-Dark") != nil {
                Image("Illustration-Smartwatch-Dark")
                    .resizable().scaledToFit().frame(height: 240)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                Spacer(minLength: SR.Space.s20)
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
    var body: some View {
        HStack(alignment: .top, spacing: SR.Space.s12) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.sr.bgMuted)
                .frame(width: 38, height: 38)
                .overlay(SRIcon(name: "teera-sun-03-solid", size: 20).foregroundStyle(Color.sr.accentEmber))
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Today’s SkillRank board is ready")
                        .srFont(.labelMD).foregroundStyle(Color.sr.textPrimary).lineLimit(1)
                    Spacer(minLength: SR.Space.s8)
                    Text("8:00 AM").srFont(.bodySM).foregroundStyle(Color.sr.textTertiary)
                }
                Text("See which agent skills are hot in your fields today.")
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
