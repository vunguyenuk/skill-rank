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
    "today-dark": ["explore", "hot today"],
    "skill-detail-dark": ["done", "before you install"],
    "saved-compare-hint-dark": ["watch", "compare them"],
    "compare-dark": ["compare", "how they differ"],
    "compare-bottom-dark": ["hot score per day", "of history", "keep"],
    "share-card": ["skillrank", "hot score"]
]

// Relative regions intentionally describe only the same iPhone simulator contract;
// these are focused regression detectors, never full visual approval.
func samples(_ image: NSBitmapImageRep, x: ClosedRange<Double>, y: ClosedRange<Double>) -> [NSColor] {
    let x0 = Int(x.lowerBound * Double(image.pixelsWide)), x1 = Int(x.upperBound * Double(image.pixelsWide))
    let y0 = Int(y.lowerBound * Double(image.pixelsHigh)), y1 = Int(y.upperBound * Double(image.pixelsHigh))
    var result: [NSColor] = []
    for py in stride(from: y0, to: y1, by: max(1, (y1 - y0) / 25)) {
        for px in stride(from: x0, to: x1, by: max(1, (x1 - x0) / 40)) {
            if let c = image.colorAt(x: px, y: py)?.usingColorSpace(.deviceRGB) { result.append(c) }
        }
    }
    return result
}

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
    let name = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
    let darkTabShots = ["ui-settings-dark", "ui-today-dark-after-appearance", "ui-settings-legal-vietnamese-dark"]
    if darkTabShots.contains(name) || name == "ui-today-light-matched" {
        let region = samples(image, x: 0.40...0.60, y: 0.92...0.955)
        guard !region.isEmpty else { return (false, "Tab theme region missing") }
        let luma = region.map { 0.2126 * $0.redComponent + 0.7152 * $0.greenComponent + 0.0722 * $0.blueComponent }
            .reduce(0, +) / CGFloat(region.count)
        let isDark = darkTabShots.contains(name)
        guard isDark ? luma < 0.50 : luma > 0.60 else {
            return (false, "Native tab appearance mismatch (mean luma \(String(format: "%.3f", luma)))")
        }
    }
    // Stable, mostly empty tab surroundings isolate the selected glyph/label;
    // skip scrolled content and overlays where unrelated orange could fool this check.
    let tabAccentShots = ["ui-today-dark-after-appearance", "ui-today-light-matched", "ui-saved-empty-light", "ui-settings-dark"]
    if tabAccentShots.contains(name) {
        let region = samples(image, x: 0.04...0.96, y: 0.91...0.98)  // 4 tabs (02/01): Explore sits left, Settings right
        let ember = region.filter {
            $0.redComponent > 0.40 && $0.redComponent > $0.greenComponent * 1.30 &&
            $0.greenComponent > $0.blueComponent * 1.12
        }
        guard ember.count >= 4 else { return (false, "Selected native tab has no ember accent") }
    }
    if name == "welcome-dark" {
        let region = samples(image, x: 0.50...0.97, y: 0.07...0.23)
        let warm = region.filter { $0.redComponent > 0.28 && $0.redComponent > $0.greenComponent * 1.18 && $0.greenComponent > $0.blueComponent * 1.10 }
        guard warm.count >= 8 else { return (false, "Welcome ember artwork missing from heading region") }
    }
    if smoke {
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
