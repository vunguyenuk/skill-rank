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
    /// history.json cùng kho, bộ gom đăng mỗi sáng cùng với bảng.
    static let historyURL = URL(string: "https://6ehhzwmt0h9hljov.public.blob.vercel-storage.com/history.json")!

    private(set) var board: Board?
    private(set) var phase: Phase = .loading
    /// true khi đang hiện bảng lưu trong máy vì không tải được bảng mới.
    private(set) var isOffline = false
    private(set) var savedAt: Date?

    /// Điểm theo ngày của các bảng máy này đã tải. Chỉ dùng khi chưa có history.json của bộ gom.
    let history = ScoreHistory()
    /// Tệp lịch sử của bộ gom, giữ bản gần nhất trong máy.
    private(set) var published: BoardHistory?

    private let session: URLSession
    private let cacheURL: URL
    private let historyCacheURL: URL

    init(session: URLSession = .shared) {
        self.session = session
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        self.cacheURL = caches.appendingPathComponent("latest-board.json")
        self.historyCacheURL = caches.appendingPathComponent("history.json")
        if let data = try? Data(contentsOf: historyCacheURL) {
            published = try? JSONDecoder().decode(BoardHistory.self, from: data)
        }
        if let data = try? Data(contentsOf: cacheURL), let saved = try? JSONDecoder().decode(Board.self, from: data) {
            board = saved
            history.record(saved)
            savedAt = (try? FileManager.default.attributesOfItem(atPath: cacheURL.path)[.modificationDate]) as? Date
        }
    }

    #if DEBUG
    /// Chỉ bản dựng thử: ghi mỗi lần app hỏi máy chủ, để máy Mac của GitHub đếm số lần tải mỗi lần mở app.
    static func logRequest(_ name: String, _ response: URLResponse?, _ bytes: Int) {
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        let line = "\(name) \(code) \(bytes)B\n"
        let url = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("request-log.txt")
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close() }
        else { try? Data(line.utf8).write(to: url) }
    }
    #endif

    func refresh() async {
        if board == nil { phase = .loading }
        do {
            var request = URLRequest(url: Self.latestURL)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await session.data(for: request)
            #if DEBUG
            Self.logRequest("latest", response, data.count)
            #endif
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let fresh = try JSONDecoder().decode(Board.self, from: data)
            board = fresh
            history.record(fresh)
            isOffline = false
            phase = .loaded
            try? data.write(to: cacheURL, options: .atomic)
            savedAt = Date()
            await refreshHistory()
        } catch {
            if board != nil {
                isOffline = true
                phase = .loaded
            } else {
                phase = .failedNothingSaved
            }
        }
    }

    /// Lịch sử của đúng ngày bảng đang hiện; khác ngày thì không dùng.
    var historyForBoard: BoardHistory? {
        guard let board, let published, published.date == board.date else { return nil }
        return published
    }

    private func refreshHistory() async {
        do {
            var request = URLRequest(url: Self.historyURL)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await session.data(for: request)
            #if DEBUG
            Self.logRequest("history", response, data.count)
            #endif
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return }
            published = try JSONDecoder().decode(BoardHistory.self, from: data)
            try? data.write(to: historyCacheURL, options: .atomic)
        } catch {
            // Chưa có tệp hoặc mất mạng: biểu đồ dùng bảng đã tải trong máy.
        }
    }
}
