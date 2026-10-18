import SwiftData
import SwiftUI
import TrialKit

@main
struct TrialAlarmApp: App {
    var body: some Scene {
        WindowGroup {
            SubscriptionListView()
        }
        // ponytail: 앱 전용 저장소. 3단계에서 공유 확장을 붙일 때 App Group 컨테이너로 옮긴다.
        .modelContainer(for: Subscription.self)
    }
}
