import BackgroundTasks
import SwiftData
import SwiftUI
import TrialKit
import UserNotifications

@main
struct TrialAlarmApp: App {
    @UIApplicationDelegateAdaptor private var appDelegate: AppDelegate

    init() {
        #if DEBUG
        // 화면 확인·스토어 스크린샷용: `-seedSamples` 인자로 실행하면 샘플 구독으로 바꾼다
        if CommandLine.arguments.contains("-seedSamples") { Self.seedSamples() }
        #endif
    }

    #if DEBUG
    @MainActor
    private static func seedSamples() {
        let context = SharedStore.container.mainContext
        try? context.delete(model: Subscription.self)
        let day = { (n: Int) in Calendar.current.date(byAdding: .day, value: n, to: .now)! }
        // 마감: 웹은 갱신일 하루 전, App Store는 이틀 전 → 오늘·내일·이번 주·나중이 고루 보이게 배치
        [Subscription(serviceName: "Spotify", kind: .trial, date: day(1), priceText: "$11.99", store: .web),
         Subscription(serviceName: "Duolingo", kind: .trial, date: day(3), priceText: "$12.99", store: .appStore),
         Subscription(serviceName: "Adobe Creative Cloud", kind: .renewal, cycle: .yearly, date: day(4), priceText: "$263.88", store: .web),
         Subscription(serviceName: "ChatGPT Plus", kind: .trial, date: day(6), priceText: "$20.00", store: .web),
         Subscription(serviceName: "Netflix", kind: .renewal, cycle: .monthly, date: day(19), priceText: "$15.49", store: .web, status: .kept),
         Subscription(serviceName: "Notion AI", kind: .trial, date: day(-2), priceText: "$10.00", store: .web),
         Subscription(serviceName: "YouTube Premium", kind: .renewal, cycle: .yearly, date: day(41), priceText: "$139.99", store: .appStore),
         Subscription(serviceName: "Canva", kind: .trial, date: day(12), store: .web, status: .cancelled)]
            .forEach(context.insert)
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
    static let refreshTaskID = "com.nimuseel.trialalarm.refresh"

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
        TrialAlarmApp.scheduleBackgroundRefresh()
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
