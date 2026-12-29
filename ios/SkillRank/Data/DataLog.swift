import Foundation
import os

/// Ghi lại lỗi đọc/ghi tệp trong máy thay vì bỏ qua im lặng. Chỉ hiện trong Console của Xcode,
/// không gửi đi đâu và không chứa dữ liệu của người dùng ngoài tên tệp.
enum DataLog {
    static let logger = Logger(subsystem: "com.vunguyenuk.skillrank", category: "data")

    static func failed(_ action: String, _ file: URL, _ error: Error) {
        logger.error("\(action, privacy: .public) \(file.lastPathComponent, privacy: .public) failed: \(String(describing: error), privacy: .public)")
    }

    /// Ghi tệp; lỗi thì ghi lại rồi bỏ qua (bảng vẫn còn trong bộ nhớ, lần sau ghi lại).
    static func write(_ data: Data, to url: URL) {
        do { try data.write(to: url, options: .atomic) } catch { failed("write", url, error) }
    }

    /// Đọc và giải mã một tệp trong máy. Chưa có tệp thì trả nil, không ghi gì; tệp hỏng thì ghi lại.
    static func read<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        do { return try JSONDecoder().decode(type, from: data) } catch { failed("decode", url, error); return nil }
    }
}

extension URL {
    /// Địa chỉ cố định viết sẵn trong code. Sai chính tả thì dừng ngay khi chạy thử, thay vì dấu ! rải khắp nơi.
    init(constant: StaticString) {
        guard let url = URL(string: "\(constant)") else { preconditionFailure("Invalid constant URL: \(constant)") }
        self = url
    }
}
