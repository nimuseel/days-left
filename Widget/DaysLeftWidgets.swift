import SwiftUI
import WidgetKit

@main
struct DaysLeftWidgets: WidgetBundle {
    var body: some Widget {
        UpcomingWidget()
        SpendingWidget()
    }
}
