import Foundation
import Observation

/// Tải bảng mới nhất của bộ gom và giữ bản gần nhất trong máy để xem khi mất mạng.
@MainActor
@Observable
final class BoardStore {
    enum Phase: Equatable {
        case loading
        case loaded
        /// Không tải được và trong máy chưa có bảng nào.
        case failedNothingSaved
    }

    /// latest.json công khai trên Vercel Blob của dự án skill-rank.
    static let latestURL = URL(string: "https://6ehhzwmt0h9hljov.public.blob.vercel-storage.com/latest.json")!

    private(set) var board: Board?
    private(set) var phase: Phase = .loading
    /// true khi đang hiện bảng lưu trong máy vì không tải được bảng mới.
    private(set) var isOffline = false
    private(set) var savedAt: Date?

    /// Điểm theo ngày của các bảng máy này đã tải, cho biểu đồ ở màn chi tiết.
    let history = ScoreHistory()

    private let session: URLSession
    private let cacheURL: URL

    init(session: URLSession = .shared) {
        self.session = session
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        self.cacheURL = caches.appendingPathComponent("latest-board.json")
        if let data = try? Data(contentsOf: cacheURL), let saved = try? JSONDecoder().decode(Board.self, from: data) {
            board = saved
            history.record(saved)
            savedAt = (try? FileManager.default.attributesOfItem(atPath: cacheURL.path)[.modificationDate]) as? Date
        }
    }

    func refresh() async {
        if board == nil { phase = .loading }
        do {
            var request = URLRequest(url: Self.latestURL)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await session.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let fresh = try JSONDecoder().decode(Board.self, from: data)
            board = fresh
            history.record(fresh)
            isOffline = false
            phase = .loaded
            try? data.write(to: cacheURL, options: .atomic)
            savedAt = Date()
        } catch {
            if board != nil {
                isOffline = true
                phase = .loaded
            } else {
                phase = .failedNothingSaved
            }
        }
    }
}
