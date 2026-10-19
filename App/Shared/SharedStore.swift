import SwiftData
import DaysLeftKit

/// 앱과 공유 확장이 함께 쓰는 저장소(App Group)
enum SharedStore {
    static let appGroup = "group.com.nimuseel.daysleft"

    static let container: ModelContainer = {
        do {
            return try ModelContainer(for: Subscription.self,
                                      configurations: ModelConfiguration(groupContainer: .identifier(appGroup)))
        } catch {
            fatalError("App Group 저장소를 열 수 없음: \(error)")
        }
    }()
}
