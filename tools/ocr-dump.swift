// 스크린샷을 앱과 같은 Vision 설정으로 OCR해 파서 테스트용 JSON으로 저장한다.
// 사용법: swift tools/ocr-dump.swift fixtures/screenshots fixtures/ocr
import Foundation
import ImageIO
import Vision

struct Line: Codable {
    let text: String
    let confidence: Float
    // Vision 정규화 좌표(0~1, 원점은 왼쪽 아래) 그대로 저장
    let x, y, width, height: Double
}

let args = CommandLine.arguments
guard args.count == 3 else {
    print("usage: swift tools/ocr-dump.swift <screenshots-dir> <out-dir>")
    exit(1)
}
let inDir = URL(fileURLWithPath: args[1])
let outDir = URL(fileURLWithPath: args[2])
let imageExtensions: Set = ["png", "jpg", "jpeg", "heic"]
// 구독 화면에 Apple 계정 이메일이 찍히므로 커밋되는 JSON에서는 가린다
let email = try Regex(#"[\w.+-]+@[\w-]+(\.[\w-]+)+"#)

let files = try FileManager.default.contentsOfDirectory(at: inDir, includingPropertiesForKeys: nil)
    .filter { imageExtensions.contains($0.pathExtension.lowercased()) }
    .sorted { $0.lastPathComponent < $1.lastPathComponent }

for file in files {
    guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        print("skip (읽을 수 없는 이미지): \(file.lastPathComponent)")
        continue
    }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    // Vision은 첫 언어 기준으로 한중일 글자를 읽어 섞인 언어를 함께 못 읽는다.
    // 앱도 기기 언어를 첫 번째로 쓰므로, 파일명 앞의 로케일(예: ja-JP_detail_trial_1.png)을 첫 언어로 둔다.
    let locale = String(file.lastPathComponent.prefix { $0 != "_" })
    request.recognitionLanguages = [locale, "en-US"]
    try VNImageRequestHandler(cgImage: image).perform([request])

    let lines = (request.results ?? []).compactMap { obs -> Line? in
        guard let top = obs.topCandidates(1).first else { return nil }
        let box = obs.boundingBox
        return Line(text: top.string.replacing(email, with: "user@example.com"),
                    confidence: top.confidence,
                    x: box.minX, y: box.minY, width: box.width, height: box.height)
    }
    let out = outDir.appendingPathComponent(file.deletingPathExtension().lastPathComponent + ".json")
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    try encoder.encode(lines).write(to: out)
    print("\(file.lastPathComponent) → \(lines.count)줄")
}
