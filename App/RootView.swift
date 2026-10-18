import SwiftUI

enum AppTab: Hashable {
    case today, screenshot, services, manual
}

/// 하단 탭: 오늘 / 스크린샷 / 서비스 / 직접 입력. 어느 탭에서 저장하든 오늘 탭으로 돌아와 방금 등록한 구독을 보여 준다.
struct RootView: View {
    @State private var tab = AppTab.today

    init() {
        #if DEBUG
        // 화면 확인·스토어 스크린샷용: `-tab screenshot|services|manual` 인자로 해당 탭에서 시작한다
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "-tab"), i + 1 < args.count {
            let start: AppTab? = ["screenshot": .screenshot, "services": .services, "manual": .manual][args[i + 1]]
            if let start { _tab = State(initialValue: start) }
        }
        #endif
    }

    var body: some View {
        TabView(selection: $tab) {
            SubscriptionListView(goTo: { tab = $0 })
                .tabItem { Label("오늘", systemImage: "calendar") }
                .tag(AppTab.today)
            ScreenshotImportView(onSaved: { tab = .today })
                .tabItem { Label("스크린샷", systemImage: "text.viewfinder") }
                .tag(AppTab.screenshot)
            PresetListView(onSaved: { tab = .today })
                .tabItem { Label("서비스", systemImage: "square.grid.2x2") }
                .tag(AppTab.services)
            ManualEntryView(onSaved: { tab = .today })
                .tabItem { Label("직접 입력", systemImage: "square.and.pencil") }
                .tag(AppTab.manual)
        }
    }
}

/// 직접 입력 탭. 저장하면 빈 양식으로 다시 시작한다.
private struct ManualEntryView: View {
    let onSaved: () -> Void
    @State private var form = UUID()

    var body: some View {
        SubscriptionEditView(draft: Draft(), isEmbedded: true, onSaved: {
            form = UUID()
            onSaved()
        })
        .id(form)
    }
}
