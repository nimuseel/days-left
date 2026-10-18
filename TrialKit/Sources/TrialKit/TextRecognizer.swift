import Foundation
import ImageIO
import Vision

public enum TextRecognizer {
    public enum Failure: Error { case unreadableImage }

    /// tools/ocr-dump.swift와 같은 설정으로 이미지를 OCR한다.
    public static func recognize(imageData: Data) throws -> [OCRLine] {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw Failure.unreadableImage }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        // Vision은 첫 언어 기준으로 한중일 글자를 읽는다. 구독 화면은 기기 언어로 나오므로 기기 언어를 앞에 둔다.
        let supported = try request.supportedRecognitionLanguages()
        let preferred = Locale.preferredLanguages.compactMap { lang in
            supported.first { $0.hasPrefix(String(lang.prefix(2))) }
        }
        request.recognitionLanguages = preferred + ["en-US"]
        try VNImageRequestHandler(cgImage: image).perform([request])

        return (request.results ?? []).compactMap { obs in
            guard let top = obs.topCandidates(1).first else { return nil }
            let box = obs.boundingBox
            return OCRLine(text: top.string, confidence: top.confidence,
                           x: box.minX, y: box.minY, width: box.width, height: box.height)
        }
    }
}
