import Foundation
import TrialKit

/// 저장 전 편집 중인 값. 스크린샷·텍스트·프리셋·직접 입력이 모두 이 형태로 편집 화면에 들어온다.
struct Draft: Identifiable {
    let id = UUID()
    var serviceName = ""
    var kind: Subscription.Kind = .trial
    var cycle: Subscription.Cycle = .monthly
    var date = Calendar.current.date(byAdding: .day, value: 7, to: .now)!
    var priceText = ""
    var store: Subscription.Store = .web
    var dateCandidates: [Date] = []
    var priceCandidates: [String] = []
    var existing: Subscription?

    init() {}

    init(_ subscription: Subscription) {
        serviceName = subscription.serviceName
        kind = subscription.kind
        cycle = subscription.cycle ?? .monthly
        date = subscription.date
        priceText = subscription.priceText ?? ""
        store = subscription.store
        existing = subscription
    }

    init?(_ detected: DetectedSubscription) {
        guard detected.kind != .expired, let date = Calendar.current.date(from: detected.date) else { return nil }
        serviceName = detected.service
        kind = detected.kind == .trial ? .trial : .renewal
        self.date = date
        priceText = detected.price ?? ""
        store = .appStore
    }

    /// Apple 구독 화면이면 항목을 그대로, 형식을 모르면 날짜·금액 후보만 담은 초안 하나를 돌려준다. 항상 1개 이상.
    static func imported(from lines: [OCRLine]) -> [Draft] {
        let drafts = TrialParser.parseAppleSubscriptions(lines).compactMap(Draft.init)
        if !drafts.isEmpty { return drafts }

        let found = TrialParser.candidates(lines)
        var draft = Draft()
        draft.dateCandidates = found.dates.compactMap { Calendar.current.date(from: $0) }
        draft.priceCandidates = found.prices
        if let first = draft.dateCandidates.first { draft.date = first }
        return [draft]
    }

    static func imported(fromText text: String) -> [Draft] {
        imported(from: OCRLine.lines(fromText: text))
    }
}
