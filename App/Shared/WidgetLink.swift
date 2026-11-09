import Foundation
import WidgetKit

/// 위젯을 눌렀을 때 앱이 열 화면(daysleft://…). 앱은 onOpenURL에서 AppRouter 요청으로 바꾼다
enum WidgetLink {
    static let scheme = "daysleft"

    static func subscription(_ id: UUID) -> URL { URL(string: "\(scheme)://subscription/\(id.uuidString)")! }
    static let today = URL(string: "\(scheme)://today")!
    static let spending = URL(string: "\(scheme)://spending")!

    /// 구독이 바뀔 때마다(알림 재예약과 같은 때) 위젯도 다시 그린다
    static func reload() {
        WidgetCenter.shared.reloadAllTimelines()
    }
}
