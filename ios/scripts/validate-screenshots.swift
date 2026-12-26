import AppKit
import Foundation

// Catch blank capture / launch failures. A nonblank screenshot is not proof of UX quality.
guard CommandLine.arguments.count > 1 else { fatalError("No screenshots") }
for path in CommandLine.arguments.dropFirst() {
    guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
          let image = NSBitmapImageRep(data: data),
          image.pixelsWide >= 300, image.pixelsHigh >= 500 else {
        fatalError("Missing or undersized screenshot: \(path)")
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
    guard count > 100, colors.count >= 6 else { fatalError("Blank/uniform screenshot: \(path) (\(colors.count) colors)") }
    print("Verified screenshot: \(path) — \(image.pixelsWide)x\(image.pixelsHigh), \(colors.count) sampled colors")
}
