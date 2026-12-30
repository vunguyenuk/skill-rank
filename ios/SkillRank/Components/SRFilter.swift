import SwiftUI

/// Thanh chọn của Teera (For you / All): khung viên thuốc nền muted, mục đang chọn nổi lên.
/// Mỗi mục cao 36 cho dễ bấm, cả khung 44 theo vùng bấm tối thiểu của iPhone.
struct SRFilter<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String

    var body: some View {
        HStack(spacing: SR.Space.s2) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    selection = option
                } label: {
                    Text(label(option))
                        .srFont(.captionMedium)
                        .foregroundStyle(isSelected ? Color.sr.textPrimary : Color.sr.textTertiary)
                        .padding(.horizontal, SR.Space.s12)
                        .frame(minWidth: SR.Size.controlLg, minHeight: 36)
                        .background {
                            if isSelected {
                                Capsule().fill(Color.sr.actionSecondaryBg)
                                    .overlay(Capsule().strokeBorder(Color.sr.borderDefault, lineWidth: 1))
                                    .shadow(color: .black.opacity(0.08), radius: 2, x: 0, y: 1)
                            }
                        }
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(SR.Space.s2)
        .frame(minHeight: SR.Size.controlLg)
        .background(Color.sr.bgMuted, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.sr.borderSubtle, lineWidth: 1))
    }
}
