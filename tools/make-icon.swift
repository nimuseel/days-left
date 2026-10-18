// 앱 아이콘과 워드마크용 작은 아이콘을 만든다: 세이지 바탕 + 크림 말풍선 + 테라코타 "D-?"(앱 이름 "며칠남았지?"를 말하는 모양).
// 사용법:
//   swift tools/make-icon.swift <출력.png>               앱 아이콘(1024×1024, 알파 없음 — App Store 규격)
//   swift tools/make-icon.swift --mark <imageset 폴더>    앱 안에서 쓰는 아이콘 96pt 1x/2x/3x(둥근 모서리, 투명 배경).
//                                                         워드마크(28pt)·온보딩(88pt)에서 줄여 쓴다
import AppKit
import UniformTypeIdentifiers

let space = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: Int, _ alpha: Double = 1) -> CGColor {
    CGColor(srgbRed: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, alpha: alpha)
}

/// 아이콘 그림. 좌표는 1024 기준으로 쓰고 크기에 맞춰 줄인다.
/// rounded면 iOS 아이콘처럼 모서리를 둥글게 잘라 투명하게 둔다(앱 아이콘은 iOS가 직접 자르므로 각진 그대로).
func render(pixels: Int, rounded: Bool) -> CGImage {
    let alpha = rounded ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast
    let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: alpha.rawValue)!
    let k = Double(pixels) / 1024
    ctx.scaleBy(x: k, y: k)
    if rounded {
        // iOS 앱 아이콘 모서리 비율(약 22.5%)
        ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 1024, height: 1024), cornerWidth: 230, cornerHeight: 230, transform: nil))
        ctx.clip()
    }

    // 바탕: 팔레트 세이지(D4E2D4)를 진하게 한 그라데이션
    ctx.drawLinearGradient(CGGradient(colorsSpace: space, colors: [color(0x9DBB9F), color(0x6E9475)] as CFArray, locations: [0, 1])!,
                           start: CGPoint(x: 0, y: 1024), end: CGPoint(x: 1024, y: 0), options: [])

    // 말풍선(크림 FCF8E8) + 왼쪽 아래 꼬리
    let bubble = CGMutablePath()
    bubble.addPath(CGPath(roundedRect: CGRect(x: 150, y: 290, width: 724, height: 480), cornerWidth: 200, cornerHeight: 200, transform: nil))
    bubble.move(to: CGPoint(x: 300, y: 330))
    bubble.addLine(to: CGPoint(x: 230, y: 170))
    bubble.addLine(to: CGPoint(x: 430, y: 300))
    ctx.setShadow(offset: CGSize(width: 0, height: -16 * k), blur: 36 * k, color: color(0x1E3324, 0.35))
    ctx.addPath(bubble)
    ctx.setFillColor(color(0xFCF8E8))
    ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)

    // "D-?"(테라코타 DF7861, SF Rounded Heavy)를 말풍선 가운데에
    var font = NSFont.systemFont(ofSize: 300, weight: .heavy)
    if let rounded = font.fontDescriptor.withDesign(.rounded) { font = NSFont(descriptor: rounded, size: 300)! }
    let label = NSAttributedString(string: "D-?", attributes: [.font: font, .foregroundColor: NSColor(cgColor: color(0xDF7861))!])
    let line = CTLineCreateWithAttributedString(label)
    ctx.textMatrix = .identity
    let bounds = CTLineGetImageBounds(line, ctx)
    ctx.textPosition = CGPoint(x: 512 - bounds.width / 2 - bounds.minX, y: 530 - bounds.height / 2 - bounds.minY)
    CTLineDraw(line, ctx)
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
    let points = 96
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
