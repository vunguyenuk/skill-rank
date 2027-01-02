// swift-tools-version:5.9
// Kiểm thử phần dữ liệu của app (đọc bảng, gộp danh sách đã lưu, khi nào tải bảng, giờ thông báo).
// Dùng thẳng các tệp trong SkillRank/Data, chạy bằng `swift test` trên máy Mac của GitHub.
import PackageDescription

let package = Package(
    name: "SkillRankCore",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "SkillRankCore",
            path: "SkillRank/Data",
            sources: ["Board.swift", "BoardRevision.swift", "BoardStore.swift", "LocalHistory.swift", "DailyNotification.swift", "Overlap.swift", "SavedWatch.swift", "Evidence.swift", "L10n.swift", "DataLog.swift"]
        ),
        .testTarget(
            name: "SkillRankCoreTests",
            dependencies: ["SkillRankCore"],
            path: "Tests/SkillRankCoreTests"
        ),
    ]
)
