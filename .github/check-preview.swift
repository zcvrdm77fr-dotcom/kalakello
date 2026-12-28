// Build helper for simctl. Retry blank launch frames on a busy runner and
// require the actual Jarijahti menu artwork, beyond its empty WebKit shell.
import Foundation
import CoreGraphics
import ImageIO

let url = URL(fileURLWithPath: CommandLine.arguments[1])
guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { exit(1) }

let w = 96, h = 192
var rgb = [UInt8](repeating: 0, count: w*h*4)
rgb.withUnsafeMutableBytes { bytes in
    let context = CGContext(data: bytes.baseAddress, width: w, height: h, bitsPerComponent: 8,
                            bytesPerRow: 4*w, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue |
                                CGBitmapInfo.byteOrder32Big.rawValue)!
    context.interpolationQuality = .medium
    context.draw(image, in: CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)))
}
var color = 0, gold = 0
for i in stride(from: 0, to: rgb.count, by: 4) {
    let r = Int(rgb[i]), g = Int(rgb[i+1]), b = Int(rgb[i+2])
    if max(r,g,b) - min(r,g,b) > 18 { color += 1 }
    if r > 210 && g > 145 && b < 145 && g - b > 36 { gold += 1 }
}
let feature = CommandLine.arguments[2]
print("\(feature) / colored pixels \(color), gold \(gold)")
guard color > 1000, feature != "game" || gold > 300 else { exit(1) }
