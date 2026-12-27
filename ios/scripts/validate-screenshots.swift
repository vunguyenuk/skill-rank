import AppKit
import Foundation
import Vision

// Report every required image. Nonblank and OCR checks are diagnostic, not visual approval.
let args = Array(CommandLine.arguments.dropFirst())
let smoke = args.first == "--smoke"
let paths = smoke ? Array(args.dropFirst()) : args
guard !paths.isEmpty else {
    print("::error title=Screenshot validator::No screenshots supplied")
    exit(1)
}
let smokeMarkers: [String: [String]] = [
    "welcome-dark": ["skillrank", "get started"],
    "today-dark": ["today", "search skills"],
    "skill-detail-dark": ["done", "hot score"],
    "saved-compare-hint-dark": ["saved", "compare the two"],
    "compare-dark": ["compare", "head to head"],
    "compare-bottom-dark": ["hot score per day", "of history", "keep"],
    "share-card": ["skillrank", "hot score"]
]

func check(_ path: String) -> (Bool, String) {
    guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
          let image = NSBitmapImageRep(data: data),
          image.pixelsWide >= 300, image.pixelsHigh >= 500 else {
        return (false, "Missing, unreadable or undersized screenshot")
    }
    var colors = Set<Int>()
    var count = 0
    let xStep = max(1, image.pixelsWide / 75)
    let yStep = max(1, image.pixelsHigh / 125)
    for y in stride(from: image.pixelsHigh / 10, to: image.pixelsHigh * 9 / 10, by: yStep) {
        for x in stride(from: 0, to: image.pixelsWide, by: xStep) {
            guard let c = image.colorAt(x: x, y: y)?.usingColorSpace(NSColorSpace.deviceRGB) else { continue }
            let red = Int(c.redComponent * 15), green = Int(c.greenComponent * 15), blue = Int(c.blueComponent * 15)
            colors.insert(red * 256 + green * 16 + blue)
            count += 1
        }
    }
    guard count > 100, colors.count >= 6 else {
        return (false, "Blank/uniform screenshot (\(colors.count) sampled colors)")
    }
    if smoke {
        let name = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        guard let markers = smokeMarkers[name] else { return (false, "No semantic smoke contract for \(name)") }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        do {
            try VNImageRequestHandler(data: data, options: [:]).perform([request])
            let recognized = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
                .joined(separator: " ").lowercased()
            let normalized = recognized.replacingOccurrences(of: "[^a-z0-9]+", with: " ", options: .regularExpression)
            let missing = markers.filter { !normalized.contains($0) }
            if !missing.isEmpty {
                return (false, "Wrong screen or OCR could not confirm markers: \(missing.joined(separator: ", "))")
            }
        } catch {
            return (false, "OCR error: \(error.localizedDescription)")
        }
    }
    return (true, "\(image.pixelsWide)x\(image.pixelsHigh), \(colors.count) sampled colors" + (smoke ? ", screen markers confirmed" : ""))
}

var failed = 0
for path in paths {
    let (ok, detail) = check(path)
    print("QA_IMAGE\t\(path)\t\(ok ? "PASS" : "FAIL")\t\(detail)")
    if !ok {
        failed += 1
        print("::error title=Screenshot validation::\(path): \(detail)")
    }
}
exit(failed == 0 ? 0 : 1)
