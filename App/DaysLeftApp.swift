import BackgroundTasks
import SwiftData
import SwiftUI
import TipKit
import DaysLeftKit
import UserNotifications

@main
struct DaysLeftApp: App {
    @UIApplicationDelegateAdaptor private var appDelegate: AppDelegate

    init() {
        #if DEBUG
        // 화면 확인·스토어 스크린샷용: `-seedSamples` 인자로 실행하면 샘플 구독으로 바꾼다
        if CommandLine.arguments.contains("-seedSamples") {
            Self.seedSamples()
            Tips.hideAllTipsForTesting()  // 스토어 스크린샷에 팁이 찍히지 않게
        }
        #endif
        try? Tips.configure()
    }

    #if DEBUG
    @MainActor
    private static func seedSamples() {
        let context = SharedStore.container.mainContext
        try? context.delete(model: Subscription.self)
        let day = { (n: Int) in Calendar.current.date(byAdding: .day, value: n, to: .now)! }
        // 마감: 웹은 갱신일 하루 전, App Store는 이틀 전 → 오늘·내일·이번 주·나중이 고루 보이게 배치.
        // 스토어 스크린샷이 지역마다 자연스럽도록 그 지역에서 많이 쓰는 서비스·통화로 채운다(-AppleLocale로 고른다)
        let samples: [(String, Subscription.Kind, Subscription.Cycle?, Int, String?, Subscription.Store, Subscription.Status)] =
            switch Locale.current.region?.identifier {
            case "KR": [
                ("밀리의 서재", .trial, nil, 1, "₩9,900", .web, .active),
                ("티빙", .trial, nil, 4, "₩13,900", .appStore, .active),
                ("어도비", .renewal, .yearly, 4, "₩283,800", .web, .active),
                ("ChatGPT", .trial, nil, 8, "₩29,000", .appStore, .active),
                ("쿠팡", .renewal, .monthly, 9, "₩7,890", .web, .active),
                ("넷플릭스", .renewal, .monthly, 19, "₩17,000", .web, .active),
                ("Microsoft 365", .renewal, .yearly, 41, "₩119,000", .appStore, .active),
                ("듀오링고", .trial, nil, 12, nil, .appStore, .cancelled),
            ]
            case "JP": [
                ("Kindle Unlimited", .trial, nil, 1, "¥980", .web, .active),
                ("U-NEXT", .trial, nil, 4, "¥2,189", .appStore, .active),
                ("Adobe", .renewal, .yearly, 4, "¥86,880", .web, .active),
                ("ChatGPT", .trial, nil, 8, "¥3,000", .appStore, .active),
                ("Amazonプライム", .renewal, .monthly, 9, "¥600", .web, .active),
                ("Netflix", .renewal, .monthly, 19, "¥1,590", .web, .active),
                ("Microsoft 365", .renewal, .yearly, 41, "¥14,900", .appStore, .active),
                ("Duolingo", .trial, nil, 12, nil, .appStore, .cancelled),
            ]
            default: [
                ("Duolingo", .trial, nil, 1, "$12.99", .web, .active),
                ("Spotify", .trial, nil, 4, "$11.99", .appStore, .active),
                ("Adobe Creative Cloud", .renewal, .yearly, 4, "$263.88", .web, .active),
                ("ChatGPT Plus", .trial, nil, 8, "$20.00", .appStore, .active),
                ("Amazon Prime", .renewal, .monthly, 9, "$14.99", .web, .active),
                ("Netflix", .renewal, .monthly, 19, "$15.49", .web, .active),
                ("YouTube Premium", .renewal, .yearly, 41, "$139.99", .appStore, .active),
                ("Canva", .trial, nil, 12, nil, .web, .cancelled),
            ]
            }
        samples.forEach { name, kind, cycle, days, price, store, status in
            context.insert(Subscription(serviceName: name, kind: kind, cycle: cycle, date: day(days), priceText: price, store: store, status: status))
        }
        try? context.save()
    }
    #endif

    var body: some Scene {
        WindowGroup {
            RootView()
                .fontDesign(.rounded)
        }
        .modelContainer(SharedStore.container)
        .backgroundTask(.appRefresh(Self.refreshTaskID)) { await Self.refreshInBackground() }
    }

    /// project.yml의 BGTaskSchedulerPermittedIdentifiers와 같아야 한다
    static let refreshTaskID = "com.nimuseel.daysleft.refresh"

    /// 앱을 오래 열지 않아도 미리 걸어 둔 알림이 줄지 않게, iOS가 깨워 줄 때 다시 채운다(실행 시점은 iOS가 정해 보장되지 않는다)
    static func scheduleBackgroundRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: refreshTaskID)
        request.earliestBeginDate = .now.addingTimeInterval(24 * 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    @MainActor
    private static func refreshInBackground() async {
        scheduleBackgroundRefresh()
        let context = SharedStore.container.mainContext
        // 공유 확장이 같은 저장소에 쓴 내용을 다시 읽는다
        context.rollback()
        await Reminders.reschedule(context)
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Reminders.category, actions: [
                UNNotificationAction(identifier: Reminders.cancelAction, title: String(localized: "해지하러 가기"), options: [.foreground]),
                UNNotificationAction(identifier: Reminders.keepAction, title: String(localized: "유지할게요")),
            ], intentIdentifiers: []),
        ])
        DaysLeftApp.scheduleBackgroundRefresh()
        return true
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    // 알림 객체는 Sendable이 아니라서 필요한 값만 꺼내 메인 액터로 넘긴다
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let action = response.actionIdentifier
        guard let id = (response.notification.request.content.userInfo["uuid"] as? String).flatMap(UUID.init) else { return }
        await handle(action: action, subscription: id)
    }

    @MainActor
    private func handle(action: String, subscription id: UUID) async {
        let context = SharedStore.container.mainContext
        guard let s = try? context.fetch(FetchDescriptor<Subscription>(predicate: #Predicate { $0.uuid == id })).first else { return }
        switch action {
        case Reminders.cancelAction:
            await UIApplication.shared.open(Reminders.cancelLink(for: s))
        case Reminders.keepAction:
            s.status = .kept
            try? context.save()
            await Reminders.reschedule(context)
        default:
            break
        }
    }
}
