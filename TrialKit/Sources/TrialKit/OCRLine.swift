/// Vision이 인식한 한 줄. 필드는 tools/ocr-dump.swift의 JSON과 같아야 한다.
public struct OCRLine: Codable, Sendable {
    public let text: String
    public let confidence: Float
    /// Vision 정규화 좌표(0~1, 원점은 왼쪽 아래)
    public let x, y, width, height: Double

    public init(text: String, confidence: Float = 1, x: Double = 0, y: Double = 0, width: Double = 1, height: Double = 0.02) {
        self.text = text
        self.confidence = confidence
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    var top: Double { y + height }

    /// 메일 본문처럼 공유된 텍스트는 줄마다 OCR 한 줄로 본다(같은 열, 위에서 아래로).
    public static func lines(fromText text: String) -> [OCRLine] {
        text.split(whereSeparator: \.isNewline).enumerated().map { i, line in
            OCRLine(text: String(line), y: 1 - Double(i) * 0.01, height: 0.005)
        }
    }
}
