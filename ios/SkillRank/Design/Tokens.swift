import SwiftUI
import UIKit
import Combine

// Khoảng cách, bo góc, kích thước theo bộ biến Teera (space/*, radius/*).
enum SR {
    enum Space {
        static let s2: CGFloat = 2
        static let s4: CGFloat = 4
        static let s6: CGFloat = 6
        static let s8: CGFloat = 8
        static let s12: CGFloat = 12
        static let s16: CGFloat = 16
        static let s20: CGFloat = 20
    }

    enum Radius {
        static let sm: CGFloat = 8
        static let lg: CGFloat = 12
        static let xl: CGFloat = 16
        static let sheet: CGFloat = 20
        static let full: CGFloat = 999
    }

    enum Size {
        /// Vùng bấm tối thiểu của iPhone.
        static let controlLg: CGFloat = 44
        /// Ô logo nguồn trong dòng skill.
        static let sourceLogo: CGFloat = 20
        /// Logo trong ô, theo tỉ lệ logo mô hình của Teera (14 trong 24).
        static let sourceLogoGlyph: CGFloat = 12
        static let disclosure: CGFloat = 16
        static let rankColumn: CGFloat = 28
    }

    enum Motion {
        static let toastDuration: Double = 2
        static let copyFeedbackDuration: Double = 6
        /// Thanh có nút Undo cần ở lâu hơn để kịp đọc và bấm; VoiceOver bật thì giữ tới khi đóng.
        static let undoToastDuration: Double = 6
    }
}

extension View {
    /// Thẻ của Teera: nền raised, viền subtle, bo 16, bóng raised.
    func srCard(radius: CGFloat = SR.Radius.xl) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self
            .background {
                shape.fill(Color.sr.bgRaised)
                    .shadow(color: .black.opacity(0.06), radius: 3, x: 0, y: 1)
            }
            .overlay(shape.strokeBorder(Color.sr.borderSubtle, lineWidth: 1))
    }
}

/// Thẻ nổi của Compare v3: nền color/bg/hover, viền color/border/default, bo 20,
/// bóng Teera Elevation/Overlay (0/4 blur 8 đen 32%, 0/16 blur 40 đen 40%), chỉ trên nền thẻ.
/// Ở chế độ sáng bóng đen đó quá nặng trên nền trắng nên giảm độ đậm.
private struct SROverlayCard: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: SR.Radius.sheet, style: .continuous)
        let dark = scheme == .dark
        return content
            .background {
                // Elevation belongs to the card surface. A flat opaque interior
                // keeps large and small label contrast stable, independently of the shadow.
                shape.fill(Color.sr.bgHover)
                    .shadow(color: .black.opacity(dark ? 0.32 : 0.06), radius: 4, x: 0, y: 4)
                    .shadow(color: .black.opacity(dark ? 0.40 : 0.08), radius: 20, x: 0, y: 16)
            }
            .overlay(shape.strokeBorder(Color.sr.borderDefault, lineWidth: 1))
    }
}

extension View {
    func srOverlayCard() -> some View { modifier(SROverlayCard()) }
}

/// A pushed screen with a visible native tab needs a real scroll viewport,
/// not text that fades under the tab's glass. The TabView still owns the
/// bottom safe area. Reserve only a small 8-point clearance as a
/// non-scrolling sibling; all content remains reachable through ScrollView.
struct SRTabScrollViewport<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            scrollContent
            Color.sr.bgCanvas
                .frame(height: SR.Space.s8)
                .accessibilityHidden(true)
        }
        // Make the real bounded viewport an accessibility container, not an
        // ungrouped set of children with frames extending into the glass tab.
        // .contain preserves every child (including native scroll actions).
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var scrollContent: some View {
        if #available(iOS 26.0, *) {
            // Native iOS 26 scroll-edge blur is for overlapping controls.
            // This viewport intentionally ends before those controls.
            content.scrollEdgeEffectHidden(true, for: .bottom)
        } else {
            content
        }
    }
}


/// Finite screen sections hosted by real, self-sizing UIKit rows. A row that
/// leaves the native viewport is recycled by UITableView, rather than leaving
/// a SwiftUI stack of offscreen accessibility descendants registered on screen.
/// Real child controls and labels are hosted unchanged; no audit-time filters.
@MainActor
struct SRNativeSection {
    let id: String
    let content: AnyView

    init<Content: View>(_ id: String, @ViewBuilder content: () -> Content) {
        self.id = id
        self.content = AnyView(content())
    }
}

@MainActor
private final class SRNativeSectionModel: ObservableObject {
    @Published var content: AnyView

    init(content: AnyView) {
        self.content = content
    }
}

@MainActor
private struct SRNativeSectionHost: View {
    @ObservedObject var model: SRNativeSectionModel

    var body: some View {
        model.content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SR.Space.s20)
            .padding(.bottom, SR.Space.s16)
    }
}

/// UIKit owns clipping, scrolling, cell lifecycle and accessibility. Stable
/// models keep the same hosted SwiftUI controls when data or text sizes change.
@MainActor
struct SRNativeSectionScroll: UIViewRepresentable {
    let sections: [SRNativeSection]
    var requestedID: String? = nil
    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UITableView {
        let table = UITableView(frame: .zero, style: .plain)
        table.backgroundColor = .clear
        table.separatorStyle = .none
        table.allowsSelection = false
        table.cellLayoutMarginsFollowReadableWidth = false
        table.insetsContentViewsToSafeArea = false
        table.clipsToBounds = true
        table.contentInsetAdjustmentBehavior = .never
        table.contentInset = UIEdgeInsets(top: SR.Space.s8, left: 0, bottom: SR.Space.s4, right: 0)
        table.rowHeight = UITableView.automaticDimension
        table.estimatedRowHeight = 180
        table.selfSizingInvalidation = .enabledIncludingConstraints
        if #available(iOS 26.0, *) { table.bottomEdgeEffect.isHidden = true }
        table.register(UITableViewCell.self, forCellReuseIdentifier: "section")
        table.dataSource = context.coordinator
        table.accessibilityIdentifier = "sr-native-section-scroll"
        return table
    }

    func updateUIView(_ table: UITableView, context: Context) {
        let snapshot = sections.map { section in
            SRNativeSection(section.id) {
                section.content
                    .environment(\.locale, locale)
                    .environment(\.colorScheme, colorScheme)
            }
        }
        let coordinator = context.coordinator
        coordinator.generation += 1
        let generation = coordinator.generation
        let size = dynamicTypeSize
        let request = requestedID
        // Do not publish nested SwiftUI state during the parent's update pass.
        // Drop superseded snapshots, not rows or accessibility elements.
        DispatchQueue.main.async { [weak table, weak coordinator] in
            guard let table, let coordinator, coordinator.generation == generation else { return }
            coordinator.apply(snapshot, size: size, requestedID: request, to: table)
        }
    }

    @MainActor
    final class Coordinator: NSObject, UITableViewDataSource {
        private var ids: [String] = []
        private var models: [String: SRNativeSectionModel] = [:]
        private var lastSize: DynamicTypeSize?
        private var appliedRequest: String?
        var generation = 0

        fileprivate func apply(_ sections: [SRNativeSection], size: DynamicTypeSize,
                               requestedID: String?, to table: UITableView) {
            let oldIDs = ids
            let center = table.indexPathsForVisibleRows?.min {
                abs(table.rectForRow(at: $0).midY - table.bounds.midY)
                    < abs(table.rectForRow(at: $1).midY - table.bounds.midY)
            }
            let anchor = center.flatMap { oldIDs.indices.contains($0.row) ? oldIDs[$0.row] : nil }
            let changedSize = lastSize != nil && lastSize != size
            lastSize = size

            ids = sections.map(\.id)
            for section in sections {
                if let model = models[section.id] {
                    model.content = section.content
                } else {
                    models[section.id] = SRNativeSectionModel(content: section.content)
                }
            }
            models = models.filter { ids.contains($0.key) }
            if ids != oldIDs {
                table.reloadData()
            } else if changedSize {
                // A native self-sizing update preserves row identity during
                // text-size reflow, including the current semantic section.
                UIView.performWithoutAnimation {
                    table.beginUpdates()
                    table.endUpdates()
                }
            }
            table.layoutIfNeeded()
            if let requestedID, requestedID != appliedRequest,
               let row = ids.firstIndex(of: requestedID), table.bounds.height > 0 {
                table.scrollToRow(at: IndexPath(row: row, section: 0), at: .top, animated: false)
                appliedRequest = requestedID
            } else if changedSize, let anchor, let row = ids.firstIndex(of: anchor),
                      table.indexPathsForVisibleRows?.contains(IndexPath(row: row, section: 0)) != true {
                table.scrollToRow(at: IndexPath(row: row, section: 0), at: .middle, animated: false)
            }
        }

        func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
            ids.count
        }

        func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
            let cell = tableView.dequeueReusableCell(withIdentifier: "section", for: indexPath)
            let model = models[ids[indexPath.row]]!
            cell.backgroundColor = .clear
            cell.selectionStyle = .none
            cell.contentConfiguration = UIHostingConfiguration {
                SRNativeSectionHost(model: model)
            }.margins(.all, 0)
            return cell
        }
    }
}
