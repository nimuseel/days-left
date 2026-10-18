// 앱 아이콘과 워드마크용 작은 아이콘을 만든다: 테라코타 그라데이션 + 크림색 알람시계.
// 사용법:
//   swift tools/make-icon.swift <출력.png>               앱 아이콘(1024×1024, 알파 없음 — App Store 규격)
//   swift tools/make-icon.swift --mark <imageset 폴더>    오늘 탭 워드마크용 28pt 1x/2x/3x(둥근 모서리, 투명 배경)
import AppKit
import UniformTypeIdentifiers

let space = CGColorSpace(name: CGColorSpace.sRGB)!

/// 아이콘 그림. rounded면 iOS 아이콘처럼 모서리를 둥글게 잘라 투명하게 둔다(앱 아이콘은 iOS가 직접 자르므로 각진 그대로).
func render(pixels: Int, rounded: Bool) -> CGImage {
    let alpha = rounded ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast
    let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: alpha.rawValue)!
    let size = Double(pixels)
    if rounded {
        // iOS 앱 아이콘 모서리 비율(약 22.5%)
        ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: size, height: size),
                           cornerWidth: size * 0.225, cornerHeight: size * 0.225, transform: nil))
        ctx.clip()
    }
    let colors = [CGColor(srgbRed: 0xDF / 255, green: 0x78 / 255, blue: 0x61 / 255, alpha: 1),
                  CGColor(srgbRed: 0xC6 / 255, green: 0x5F / 255, blue: 0x48 / 255, alpha: 1)] as CFArray
    ctx.drawLinearGradient(CGGradient(colorsSpace: space, colors: colors, locations: [0, 1])!,
                           start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])

    // 1024px 아이콘에서 기호 520pt, 아래로 12px — 크기가 달라도 같은 비율로 그린다
    let cream = NSColor(srgbRed: 0xFC / 255, green: 0xF8 / 255, blue: 0xE8 / 255, alpha: 1)
    let config = NSImage.SymbolConfiguration(pointSize: size * 520 / 1024, weight: .semibold).applying(.init(paletteColors: [cream]))
    let symbol = NSImage(systemSymbolName: "alarm.fill", accessibilityDescription: nil)!.withSymbolConfiguration(config)!
    var proposed = NSRect(origin: .zero, size: symbol.size)
    let cg = symbol.cgImage(forProposedRect: &proposed, context: nil, hints: nil)!
    let (w, h) = (symbol.size.width, symbol.size.height)
    ctx.draw(cg, in: CGRect(x: (size - w) / 2, y: (size - h) / 2 - size * 12 / 1024, width: w, height: h))
    return ctx.makeImage()!
}

func writePNG(_ image: CGImage, to path: String) {
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}

let args = CommandLine.arguments
if args.count == 3 && args[1] == "--mark" {
    let dir = args[2]
    try! FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    let points = 28
    let names = (1...3).map { $0 == 1 ? "AppMark.png" : "AppMark@\($0)x.png" }
    for scale in 1...3 {
        writePNG(render(pixels: points * scale, rounded: true), to: "\(dir)/\(names[scale - 1])")
    }
    let images = (1...3).map { #"{ "filename" : "\#(names[$0 - 1])", "idiom" : "universal", "scale" : "\#($0)x" }"# }
    let json = """
    {
      "images" : [
        \(images.joined(separator: ",\n    "))
      ],
      "info" : { "author" : "xcode", "version" : 1 }
    }

    """
    try! json.write(toFile: "\(dir)/Contents.json", atomically: true, encoding: .utf8)
} else if args.count == 2 && !args[1].hasPrefix("--") {
    writePNG(render(pixels: 1024, rounded: false), to: args[1])
} else {
    fputs("usage: make-icon.swift <out.png> | --mark <imageset-dir>\n", stderr)
    exit(1)
}
