import SwiftUI

/// "SkillRank/Compare Notes Card" (Figma 554:1746, Vu duyệt 31/12): hai skill khác nhau ở đâu.
/// Mỗi ô lấy từ dữ liệu bộ gom đã có (mô tả trong SKILL.md, lĩnh vực, độ dài khi nạp).
/// Thiếu dữ liệu ở cả hai bên thì bỏ dòng đó; Figma có dòng "Use it to" nhưng bộ gom chưa có
/// dữ liệu này nên không hiện.
struct CompareNotesCard: View {
    let first: SavedSkill
    let second: SavedSkill
    let a: BoardSkill
    let b: BoardSkill
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private struct Row: Identifiable {
        let id: String
        let label: String
        let a: String?
        let b: String?
    }

    private func clean(_ text: String?) -> String? {
        guard let t = text?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
        return t
    }

    private func fieldText(_ skill: BoardSkill) -> String? {
        let names = skill.fields.compactMap { SkillField(rawValue: $0) }.map { L10n.t($0.rawValue) }
        return names.isEmpty ? nil : names.joined(separator: ", ")
    }

    private func words(_ skill: BoardSkill) -> String? {
        skill.size.map { L10n.choose("\(ScoreText.grouped($0.words)) words", "\(ScoreText.grouped($0.words)) từ") }
    }

    private var rows: [Row] {
        [
            Row(id: "does", label: L10n.t("What it does"), a: clean(a.description), b: clean(b.description)),
            Row(id: "field", label: L10n.t("Field"), a: fieldText(a), b: fieldText(b)),
            Row(id: "length", label: L10n.t("Length"), a: words(a), b: words(b)),
        ].filter { $0.a != nil || $0.b != nil }
    }

    /// Lĩnh vực chung của hai skill (nếu có): khi đó cài cả hai thì agent nhận hai bộ quy tắc cùng loại.
    private var sharedField: String? {
        let shared = a.fields.filter(b.fields.contains).compactMap { SkillField(rawValue: $0) }
        return shared.first.map { L10n.t($0.rawValue) }
    }

    var body: some View {
        if rows.isEmpty { EmptyView() } else { card }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: SR.Space.s16) {
            HStack(alignment: .firstTextBaseline) {
                Text(L10n.t("How they differ"))
                    .srFont(.titleMD)
                    .foregroundStyle(Color.sr.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: SR.Space.s8)
                Text(L10n.t("From each SKILL.md"))
                    .srFont(.monoBody)
                    .foregroundStyle(Color.sr.textTertiary)
            }
            VStack(alignment: .leading, spacing: 0) {
                if !dynamicTypeSize.isAccessibilitySize {
                    line(label: nil, a: AnyView(name(first.name, isA: true)), b: AnyView(name(second.name, isA: false)))
                        .padding(.bottom, SR.Space.s12)
                }
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { Rectangle().fill(Color.sr.borderSubtle).frame(height: 1) }
                    if dynamicTypeSize.isAccessibilitySize {
                        stacked(row)
                    } else {
                        line(label: row.label, a: AnyView(value(row.a)), b: AnyView(value(row.b)))
                            .padding(.vertical, SR.Space.s12)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(row.label). \(first.name): \(row.a ?? L10n.t("Not listed")). \(second.name): \(row.b ?? L10n.t("Not listed"))")
                    }
                }
            }
            if let field = sharedField {
                VStack(alignment: .leading, spacing: SR.Space.s4) {
                    Text(L10n.t("If you install both"))
                        .srFont(.labelMD)
                        .foregroundStyle(Color.sr.accentEmberText)
                    Text(L10n.choose("Both are \(field) skills, so the agent gets two sets of rules. Keep one per project, or run the other with Try once.",
                                     "Cả hai đều thuộc \(field), nên agent nhận hai bộ quy tắc. Giữ một skill cho mỗi dự án, hoặc chạy skill kia bằng Try once."))
                        .srFont(.bodySM)
                        .foregroundStyle(Color.sr.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(SR.Space.s12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.sr.bgMuted, in: RoundedRectangle(cornerRadius: SR.Radius.sm, style: .continuous))
                .accessibilityElement(children: .combine)
            }
        }
        .padding(SR.Space.s16)
        .srOverlayCard()
    }

    private func line(label: String?, a: AnyView, b: AnyView) -> some View {
        HStack(alignment: .top, spacing: SR.Space.s12) {
            Text(label ?? "")
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textTertiary)
                .frame(width: 80, alignment: .leading)
                .padding(.top, 2)
            a.frame(maxWidth: .infinity, alignment: .leading)
            b.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func name(_ text: String, isA: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: SR.Space.s6) {
            Circle().fill(isA ? Color.sr.accentEmber : Color.sr.textPrimary).frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(text)
                .srFont(.labelMD)
                .foregroundStyle(Color.sr.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func value(_ text: String?) -> some View {
        Text(text ?? L10n.t("Not listed"))
            .srFont(.bodyMD)
            .foregroundStyle(text == nil ? Color.sr.textTertiary : Color.sr.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func stacked(_ row: Row) -> some View {
        VStack(alignment: .leading, spacing: SR.Space.s8) {
            Text(row.label).srFont(.captionRegular).foregroundStyle(Color.sr.textTertiary)
            VStack(alignment: .leading, spacing: SR.Space.s4) {
                name(first.name, isA: true)
                value(row.a)
            }
            VStack(alignment: .leading, spacing: SR.Space.s4) {
                name(second.name, isA: false)
                value(row.b)
            }
        }
        .padding(.vertical, SR.Space.s12)
        .accessibilityElement(children: .combine)
    }
}
