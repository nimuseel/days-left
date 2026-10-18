import SwiftData
import SwiftUI
import TrialKit
import UserNotifications

@main
struct TrialAlarmApp: App {
    @UIApplicationDelegateAdaptor private var appDelegate: AppDelegate

    var body: some Scene {
        WindowGroup {
            SubscriptionListView()
        }
        .modelContainer(SharedStore.container)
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
            await UIApplication.shared.open(Reminders.cancelURL(for: s))
        case Reminders.keepAction:
            s.status = .kept
            try? context.save()
            await Reminders.reschedule(context)
        default:
            break
        }
    }
}
