import SwiftData
import SwiftUI
import TrialKit
import UserNotifications

/// 설정: 알림 상태·시각, 앱 언어, 뒷면 탭 안내
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.modelContext) private var modelContext
    @State private var status: UNAuthorizationStatus?
    @State private var time: Date
    @State private var showingBackTapGuide = false
    @AppStorage(Reminders.enabledKey, store: Reminders.defaults) private var enabled = true
    @State private var showingContactAddress = false

    private static let contactEmail = "l08c0739@gmail.com"

    #if DEBUG
    /// 디버그: 설정을 닫은 뒤 온보딩을 다시 띄운다
    @State private var replayingOnboarding = false
    #endif

    /// 답변에 필요한 앱·iOS 버전과 언어를 본문에 미리 채운 문의 메일
    private static var contactURL: URL {
        let info = Bundle.main.infoDictionary ?? [:]
        let name = Bundle.main.localizedInfoDictionary?["CFBundleDisplayName"] as? String ?? info["CFBundleDisplayName"] as? String ?? ""
        let version = "\(info["CFBundleShortVersionString"] ?? "") (\(info["CFBundleVersion"] ?? ""))"
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = contactEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: String(localized: "\(name) 문의")),
            URLQueryItem(name: "body", value: "\n\n---\nApp \(version) · iOS \(UIDevice.current.systemVersion) · \(Locale.current.identifier)"),
        ]
        // 앱 이름의 "?"를 일부 메일 앱이 구분자로 읽으므로 인코딩한다
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "?", with: "%3F")
        return components.url!
    }

    init() {
        let t = Reminders.reminderTime
        _time = State(initialValue: Calendar.current.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: .now)!)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    switch status {
                    case .denied, .notDetermined, .none:
                        LabeledContent {
                            switch status {
                            case .denied: Text("꺼짐").foregroundStyle(Theme.urgent)
                            case .notDetermined: Text("아직 허용 안 함")
                            default: EmptyView()
                            }
                        } label: {
                            Label("알림", systemImage: "bell")
                        }
                    default:
                        // iOS에서 허용한 뒤에는 앱 안에서 켜고 끈다
                        Toggle(isOn: $enabled) { Label("알림", systemImage: "bell") }
                            .tint(Theme.prominent)
                    }
                    if status == .denied {
                        Button("설정에서 알림 켜기") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
                    } else if status == .notDetermined {
                        Button("알림 켜기") {
                            Task {
                                await Reminders.requestAuthorization()
                                status = await Reminders.authorizationStatus()
                            }
                        }
                    }
                    DatePicker("알림 시각", selection: $time, displayedComponents: .hourAndMinute)
                        .disabled(!enabled)
                } header: {
                    Text("알림")
                } footer: {
                    enabled ? Text("마감 알림을 이 시각에 보내요.") : Text("마감 알림을 보내지 않아요. 등록한 구독은 그대로 남아 있어요.")
                }
                .listRowBackground(Theme.card)

                Section {
                    // 앱별 언어는 iOS 설정에서 바꾼다. 앱 안에서 바꾸면 알림·단축어·공유 확장과 언어가 섞인다.
                    Button("앱 언어 바꾸기", systemImage: "globe") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
                } footer: {
                    Text("iOS 설정에서 이 앱의 언어를 바꿀 수 있어요.")
                }
                .listRowBackground(Theme.card)

                Section {
                    // 기본 메일 앱(Gmail 등 사용자가 고른 앱)을 연다. 메일 앱이 없으면 주소를 보여 주고 복사하게 한다
                    Button("개발자에게 문의하기", systemImage: "envelope") {
                        openURL(Self.contactURL) { accepted in if !accepted { showingContactAddress = true } }
                    }
                }
                .listRowBackground(Theme.card)

                #if DEBUG
                // 실기기 확인용(디버그 빌드에만 보임). 기존 구독은 건드리지 않고 추가·삭제한다
                Section {
                    Button { DeviceTestSamples.add(modelContext) } label: { Text(verbatim: "테스트 구독 추가") }
                    Button(role: .destructive) { DeviceTestSamples.remove(modelContext) } label: { Text(verbatim: "테스트 구독 지우기") }
                    Button {
                        replayingOnboarding = true
                        dismiss()
                    } label: { Text(verbatim: "온보딩 다시 보기") }
                } header: {
                    Text(verbatim: "디버그")
                }
                .listRowBackground(Theme.card)
                #endif

                Section {
                    Button("뒷면 탭으로 등록하는 방법", systemImage: "hand.tap") { showingBackTapGuide = true }
                } footer: {
                    // 실제 서비스 앱 아이콘을 쓰므로 상표 고지(App Store 가이드라인 5.2)
                    Text("서비스 이름과 아이콘은 각 소유자의 상표이며, 이 앱은 해당 서비스와 관련이 없어요.")
                        .padding(.top, 24)
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } }
            }
            .sheet(isPresented: $showingBackTapGuide) { BackTapGuideView() }
            #if DEBUG
            // 설정 시트가 떠 있으면 온보딩(전체 화면)을 띄울 수 없어, 시트가 닫힌 뒤에 다시 보이게 한다
            .onDisappear { if replayingOnboarding { UserDefaults.standard.set(false, forKey: OnboardingView.doneKey) } }
            #endif
            .alert("메일 앱을 열 수 없어요", isPresented: $showingContactAddress) {
                Button("주소 복사") { UIPasteboard.general.string = Self.contactEmail }
                Button("닫기", role: .cancel) {}
            } message: {
                Text("쓰시는 메일 앱에서 아래 주소로 보내 주세요.\n\(Self.contactEmail)")
            }
            .task { status = await Reminders.authorizationStatus() }
            .onChange(of: time) { _, new in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: new)
                Reminders.defaults.set(parts.hour, forKey: Reminders.hourKey)
                Reminders.defaults.set(parts.minute, forKey: Reminders.minuteKey)
                Task { await Reminders.reschedule(modelContext) }
            }
            .onChange(of: enabled) { Task { await Reminders.reschedule(modelContext) } }
        }
    }
}

#if DEBUG
/// 실기기 확인용 테스트 구독. 마감 시점(오늘·내일·이번 주·연간 14일 전·지남)과 아이콘 종류(앱 아이콘·분야 기호·첫 글자·사용자 지정)를 고루 담는다.
/// 마감 = 웹은 날짜 − 1일, App Store는 − 2일
@MainActor
enum DeviceTestSamples {
    private static var items: [Subscription] {
        let day = { (n: Int) in Calendar.current.date(byAdding: .day, value: n, to: .now)! }
        return [
            Subscription(serviceName: "쿠팡", kind: .renewal, cycle: .monthly, date: day(1), priceText: "₩7,890", store: .web),
            Subscription(serviceName: "티빙", kind: .trial, date: day(3), priceText: "₩13,900", store: .appStore),
            Subscription(serviceName: "넷플릭스", kind: .renewal, cycle: .monthly, date: day(4), priceText: "₩17,000", store: .web),
            Subscription(serviceName: "밀리의 서재", kind: .trial, date: day(8), priceText: "₩9,900", store: .web),
            Subscription(serviceName: "유튜브 프리미엄", kind: .renewal, cycle: .yearly, date: day(16), priceText: "₩149,000", store: .appStore),
            Subscription(serviceName: "ChatGPT Plus", kind: .trial, date: day(-1), priceText: "$20.00", store: .web),
            Subscription(serviceName: "클로드 프로", kind: .renewal, cycle: .monthly, date: day(2), priceText: "$20.00", store: .appStore), // 한글 별칭 + 플랜 → Claude 아이콘
            Subscription(serviceName: "ABEMAプレミアム", kind: .renewal, cycle: .monthly, date: day(21), priceText: "¥960", store: .web),
            Subscription(serviceName: "Adobe Creative Cloud", kind: .renewal, cycle: .yearly, date: day(40), priceText: "$263.88", store: .web),
            Subscription(serviceName: "마이 클라우드 백업", kind: .trial, date: day(10), store: .web),          // 키워드 → 분야 기호
            Subscription(serviceName: "동네 헬스장 PT", kind: .renewal, cycle: .monthly, date: day(12), store: .web), // 첫 글자
            Subscription(serviceName: "필라테스 센터", kind: .renewal, cycle: .monthly, date: day(6), priceText: "₩120,000",
                         store: .web, icon: ServiceIconChoice.text("🧘").encoded),
            Subscription(serviceName: "가족 데이터 쉐어", kind: .renewal, cycle: .monthly, date: day(25), store: .web,
                         icon: ServiceIconChoice.symbol("wifi").encoded, colorIndex: 3),
            Subscription(serviceName: "멜론", kind: .renewal, cycle: .monthly, date: day(30), priceText: "₩10,900",
                         store: .appStore, colorIndex: 5),                                                         // 색만 바꿈 → 앱 아이콘 대신 분야 기호
            Subscription(serviceName: "Spotify", kind: .trial, date: day(9), store: .web, status: .cancelled),
        ]
    }

    /// 이름이 같은 진짜 구독을 지우지 않도록, 추가한 구독의 uuid만 기억했다가 지운다
    private static let key = "deviceTestSampleIDs"

    static func add(_ context: ModelContext) {
        remove(context)  // 여러 번 눌러도 중복되지 않게
        let added = items
        added.forEach(context.insert)
        try? context.save()
        UserDefaults.standard.set(added.map(\.uuid.uuidString), forKey: key)
        Task { await Reminders.reschedule(context) }
    }

    static func remove(_ context: ModelContext) {
        let ids = Set(UserDefaults.standard.stringArray(forKey: key) ?? [])
        let all = (try? context.fetch(FetchDescriptor<Subscription>())) ?? []
        all.filter { ids.contains($0.uuid.uuidString) }.forEach(context.delete)
        try? context.save()
        UserDefaults.standard.removeObject(forKey: key)
        Task { await Reminders.reschedule(context) }
    }
}
#endif
