import Foundation
import SwiftData

@Model
public final class Subscription {
    public enum Kind: String, Codable, CaseIterable, Sendable { case trial, renewal }
    public enum Cycle: String, Codable, CaseIterable, Sendable { case monthly, yearly }
    public enum Store: String, Codable, CaseIterable, Sendable { case appStore, web }
    public enum Status: String, Codable, CaseIterable, Sendable { case active, cancelled, kept }

    public var serviceName: String
    public var kind: Kind
    public var cycle: Cycle?
    /// 체험이면 유료 전환일, 갱신이면 갱신일
    public var date: Date
    /// OCR로 읽은 원문 그대로 (예: "월 ₩14,900")
    public var priceText: String?
    public var store: Store
    public var status: Status

    public init(serviceName: String, kind: Kind, cycle: Cycle? = nil, date: Date,
                priceText: String? = nil, store: Store, status: Status = .active) {
        self.serviceName = serviceName
        self.kind = kind
        self.cycle = cycle
        self.date = date
        self.priceText = priceText
        self.store = store
        self.status = status
    }

    /// 해지 마감. Apple은 종료 24시간 전까지 해지하라고 안내하고, 화면에는 날짜만 나오므로 그날 0시 기준으로 하루 앞당긴다.
    public var deadline: Date { Self.deadline(for: date) }

    public static func deadline(for date: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: date))!
    }
}
