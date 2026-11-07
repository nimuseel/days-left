import SwiftUI

enum AppTab: Hashable {
    case today, screenshot, services, manual
}

/// 단축어처럼 앱 밖에서 등록한 뒤 앱을 열 때, 오늘 탭으로 와서 그 구독의 상세(편집) 화면을 연다
@MainActor @Observable
final class AppRouter {
    static let shared = AppRouter()
    struct Request: Equatable {
        let id = UUID()
        /// nil이면 오늘 탭만 보여 준다(여러 개를 등록했을 때)
        let subscription: UUID?
        /// 지출 위젯을 눌렀을 때 지출 분석을 연다
        var showsSpending = false
    }
    var request: Request?
}

/// 하단 탭: 오늘 / 스크린샷 / 서비스 / 직접 입력. 어느 탭에서 저장하든 오늘 탭으로 돌아와 방금 등록한 구독을 보여 준다.
struct RootView: View {
    @State private var tab = AppTab.today
    @AppStorage(OnboardingView.doneKey) private var onboardingDone = false

    init() {
        #if DEBUG
        // `-onboarding`은 온보딩을 다시 보여 주고, `-seedSamples`(화면 확인·스토어 스크린샷용)는 건너뛴다
        if CommandLine.arguments.contains("-onboarding") { UserDefaults.standard.set(false, forKey: OnboardingView.doneKey) }
        if CommandLine.arguments.contains("-seedSamples") { UserDefaults.standard.set(true, forKey: OnboardingView.doneKey) }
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
        .modifier(MinimizeTabBarOnScroll())
        .onChange(of: AppRouter.shared.request, initial: true) { _, new in if new != nil { tab = .today } }
        // 위젯을 누르면 그 구독(또는 오늘 탭)을 연다
        .onOpenURL { url in
            guard url.scheme == WidgetLink.scheme else { return }
            AppRouter.shared.request = .init(subscription: url.host == "subscription" ? UUID(uuidString: url.lastPathComponent) : nil,
                                             showsSpending: url.host == "spending")
        }
        .fullScreenCover(isPresented: Binding(get: { !onboardingDone }, set: { onboardingDone = !$0 })) {
            OnboardingView {
                onboardingDone = true
                tab = .today
            }
        }
    }
}

/// iOS 26: 아래로 스크롤하면 탭 바를 작은 캡슐로 접고, 위로 올리면 다시 펼친다.
/// 탭 바 높이·글자 크기는 시스템이 정해 앱에서 줄일 수 없어서, 내용을 볼 때 덜 가리게 하는 공식 방법을 쓴다.
private struct MinimizeTabBarOnScroll: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content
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
