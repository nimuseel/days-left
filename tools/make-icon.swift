// 앱 아이콘(1024×1024) 생성: 인디고 그라데이션 + 흰 알람시계. 사용법: swift tools/make-icon.swift <출력.png>
// App Store 아이콘은 알파 채널이 없어야 하므로 알파 없는 RGBX로 그린다.
import AppKit
import UniformTypeIdentifiers

let size = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

let colors = [CGColor(srgbRed: 0x63 / 255, green: 0x5B / 255, blue: 0xF2 / 255, alpha: 1),
              CGColor(srgbRed: 0x3B / 255, green: 0x30 / 255, blue: 0xC4 / 255, alpha: 1)] as CFArray
ctx.drawLinearGradient(CGGradient(colorsSpace: space, colors: colors, locations: [0, 1])!,
                       start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])

let config = NSImage.SymbolConfiguration(pointSize: 520, weight: .semibold).applying(.init(paletteColors: [.white]))
let symbol = NSImage(systemSymbolName: "alarm.fill", accessibilityDescription: nil)!.withSymbolConfiguration(config)!
var proposed = NSRect(origin: .zero, size: symbol.size)
let cg = symbol.cgImage(forProposedRect: &proposed, context: nil, hints: nil)!
let (w, h) = (symbol.size.width, symbol.size.height)
ctx.draw(cg, in: CGRect(x: (Double(size) - w) / 2, y: (Double(size) - h) / 2 - 12, width: w, height: h))

let out = URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL
let dest = CGImageDestinationCreateWithURL(out, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
