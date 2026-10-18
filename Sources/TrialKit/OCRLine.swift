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
}
