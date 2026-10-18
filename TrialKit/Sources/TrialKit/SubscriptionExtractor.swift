import Foundation
#if canImport(FoundationModels)
import FoundationModels

/// 형식이 제각각인 화면(웹 결제, 메일, 문자)을 기기 안 모델로 구조화한다.
@available(iOS 26.0, macOS 26.0, *)
public enum SubscriptionExtractor {
    @Generable
    enum Cycle {
        case monthly, yearly, unknown
    }

    @Generable
    struct Extraction {
        @Guide(description: "Name of the service or app being subscribed to, as written in the text. Not the app store, bank, card company or payment provider.")
        var service: String
        @Guide(description: "true if the text is about a free trial")
        var isTrial: Bool
        @Guide(description: "The date the free trial ends or the subscription next renews or charges, as yyyy-MM-dd. Empty if the text has no such date.")
        var date: String
        @Guide(description: "Amount charged after the trial or at renewal, copied as written with its currency. Empty if none.")
        var price: String
        @Guide(description: "Billing cycle of the paid plan")
        var cycle: Cycle
    }

    /// Apple Intelligence를 쓸 수 있는 기기에서 켜져 있을 때만 true
    public static var isAvailable: Bool { SystemLanguageModel.default.availability == .available }

    public static func extract(from lines: [OCRLine], now: Date = .now) async throws -> DetectedSubscription? {
        let text = lines.sorted { $0.top > $1.top }.map(\.text).joined(separator: "\n")
        let session = LanguageModelSession(instructions: """
            You read text captured from a subscription-related screenshot, email or message. \
            Extract only information that appears in the text. Today is \(now.formatted(.iso8601.year().month().day())).
            """)
        let e = try await session.respond(to: text, generating: Extraction.self,
                                          options: GenerationOptions(samplingMode: .greedy)).content
        let cycle: Subscription.Cycle? = switch e.cycle {
        case .monthly: .monthly
        case .yearly: .yearly
        case .unknown: nil
        }
        return TrialParser.accept(service: e.service, isTrial: e.isTrial, date: e.date, price: e.price,
                                  cycle: cycle, lines: lines, now: now)
    }
}
#endif
