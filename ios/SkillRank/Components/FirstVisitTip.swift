import SwiftUI

/// Thẻ gợi ý lần đầu vào Today (Figma 292:5669, 292:5715): nền đảo màu, bo 16, đệm 16,
/// tiêu đề Title/MD, nội dung Body/SM, chân thẻ "1 OF 2" và nút tròn nền canvas.
struct FirstVisitTip: View {
    let title: String
    let message: String
    let step: String
    let action: String
    let onAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SR.Space.s8) {
            Text(title)
                .srFont(.titleMD)
                .foregroundStyle(Color.sr.textInverse)
            Text(message)
                .srFont(.bodySM)
                .foregroundStyle(Color.sr.textInverse)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Text(step)
                    .srFont(.monoLabel)
                    .foregroundStyle(Color.sr.textInverse)
                Spacer()
                Button(action: onAction) {
                    Text(action)
                        .srFont(.bodySMMedium)
                        .foregroundStyle(Color.sr.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, SR.Space.s8)
                        .background(Color.sr.bgCanvas, in: Capsule())
                        .frame(minHeight: SR.Size.controlLg)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.top, SR.Space.s4)
        }
        .padding(SR.Space.s16)
        .frame(width: 320, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}

extension View {
    /// Gắn thẻ gợi ý dạng bong bóng có mũi chỉ (popover kiểu iPhone, không bung toàn màn).
    func firstVisitTip(isPresented: Binding<Bool>, onDismiss: @escaping () -> Void = {},
                       @ViewBuilder content: @escaping () -> FirstVisitTip) -> some View {
        popover(isPresented: isPresented, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
            content()
                .presentationCompactAdaptation(.popover)
                .presentationBackground(Color.sr.bgInverse)
                .onDisappear(perform: onDismiss)
        }
    }
}

/// "Notifications are off" (Figma 292:5761): thẻ raised, bo 16, đệm 16, hai nút chữ Turn On và Not now.
struct NotificationsOffCard: View {
    let minutes: Int
    let onTurnOn: () -> Void
    let onNotNow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SR.Space.s4) {
            Text("Notifications are off")
                .srFont(.labelMD)
                .foregroundStyle(Color.sr.textPrimary)
            Text("Turn them on to get the top skill for your field at \(DailyNotification.label(minutes)).")
                .srFont(.bodySM)
                .foregroundStyle(Color.sr.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: SR.Space.s20) {
                Button("Turn On", action: onTurnOn)
                    .srFont(.bodySMMedium)
                    .foregroundStyle(Color.sr.accentEmberText)
                    .frame(minHeight: SR.Size.controlLg)
                Button("Not now", action: onNotNow)
                    .srFont(.bodySMMedium)
                    .foregroundStyle(Color.sr.textSecondary)
                    .frame(minHeight: SR.Size.controlLg)
            }
            .padding(.top, -4)
            .padding(.bottom, -12)
        }
        .padding(SR.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.sr.bgRaised, in: RoundedRectangle(cornerRadius: SR.Radius.xl))
        .overlay(RoundedRectangle(cornerRadius: SR.Radius.xl).strokeBorder(Color.sr.borderSubtle, lineWidth: 1))
    }
}
