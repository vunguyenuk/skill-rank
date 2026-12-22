import SwiftUI

/// Tab Saved. Bước B1 chỉ có khung và màn trống; lưu skill làm ở bước sau.
struct SavedView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: SR.Space.s20) {
            ScreenHeader(title: "Saved", summary: "Nothing saved yet")
            EmptyState(systemImage: "bookmark",
                       title: "Save skills to compare them later",
                       message: "Tap Save at the bottom of any skill. Saved skills stay on this phone.")
        }
        .padding(.horizontal, SR.Space.s20)
        .padding(.top, SR.Space.s8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.sr.bgCanvas)
    }
}
