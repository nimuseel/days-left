import PhotosUI
import SwiftData
import SwiftUI
import DaysLeftKit

/// 처음 실행할 때 한 번 보여 주는 온보딩(3단계).
/// HIG: 짧게, 건너뛸 수 있게, 설명보다 직접 해 보게. 알림 권한은 방금 등록한 구독으로 알림 미리보기를 보여 준 뒤 묻는다.
struct OnboardingView: View {
    static let doneKey = "didFinishOnboarding"
    let finish: () -> Void

    private enum Step: Int, CaseIterable { case welcome, first, notify }

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Subscription.date) private var subscriptions: [Subscription]
    @State private var step = Step.welcome
    @State private var photo: PhotosPickerItem?
    @State private var imported: ImportedDrafts?
    @State private var manual: Draft?
    @State private var pickingService = false
    @State private var reading = false
    @State private var importFailed = false

    init(finish: @escaping () -> Void) {
        self.finish = finish
        #if DEBUG
        // 화면 확인용: `-onboardingStep 2|3`으로 해당 단계부터 연다
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "-onboardingStep"), i + 1 < args.count, let n = Int(args[i + 1]),
           let start = Step(rawValue: n - 1) {
            _step = State(initialValue: start)
        }
        #endif
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                StepDots(current: step.rawValue, total: Step.allCases.count)
                Spacer()
                if step != .notify {
                    Button("건너뛰기", action: finish).buttonStyle(.borderless)
                }
            }
            .padding(.horizontal, Metrics.screenMargin + 4)
            .padding(.top, Metrics.stack)

            ScrollView {
                Group {
                    switch step {
                    case .welcome: welcome
                    case .first: firstSubscription
                    case .notify: notifications
                    }
                }
                .frame(maxWidth: 520, alignment: .leading)
                .padding(.horizontal, Metrics.screenMargin + 4)
                .padding(.vertical, Metrics.section)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)

            buttons
                .controlSize(.large)
                .frame(maxWidth: 520)
                .padding(.horizontal, Metrics.screenMargin + 4)
                .padding(.bottom, Metrics.stack)
        }
        .background(AppBackground())
        .animation(.default, value: step)
        .onChange(of: photo) { _, item in
            guard let item else { return }
            photo = nil
            Task { await read(item) }
        }
        // 온보딩 안에서는 저장할 때 권한을 묻지 않는다. 다음 단계에서 이유를 보여 준 뒤 묻는다
        .sheet(item: $imported) {
            ImportFlowView(drafts: $0.drafts, onSaved: { step = .notify }, asksNotificationPermission: false)
        }
        .sheet(item: $manual) {
            SubscriptionEditView(draft: $0, onSaved: { step = .notify }, asksNotificationPermission: false)
        }
        .sheet(isPresented: $pickingService) {
            PresetListView(onSaved: { pickingService = false; step = .notify }, asksNotificationPermission: false)
        }
        .alert("이미지를 읽지 못했어요", isPresented: $importFailed) {} message: {
            Text("다른 스크린샷을 고르거나 직접 입력해 주세요.")
        }
    }

    // MARK: - 1. 소개

    private var welcome: some View {
        VStack(alignment: .leading, spacing: Metrics.section) {
            AppMarkImage(size: 88)
            VStack(alignment: .leading, spacing: 8) {
                Text("며칠남았지?").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                Text("무료 체험과 자동 갱신, 결제되기 전에 알려 드려요.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: Metrics.section) {
                benefit("text.viewfinder", "스크린샷 한 장으로 등록", "구독 화면을 캡처하면 날짜와 금액을 읽어요.")
                benefit("bell.badge", "해지 마감 전에 알림", "체험은 3일 전, 연간 갱신은 2주 전부터, 월간 갱신은 마감일에 알려요.")
                benefit("lock.shield", "기기 안에서만 처리", "스크린샷과 구독 정보는 서버로 보내지 않아요.")
            }
        }
    }

    private func benefit(_ icon: String, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: Metrics.stack + 2) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Theme.onTodayPill)
                .frame(width: 44, height: 44)
                .background(Theme.todayPill, in: .rect(cornerRadius: Metrics.pillRadius))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - 2. 첫 구독 등록(직접 해 보기)

    private var firstSubscription: some View {
        VStack(alignment: .leading, spacing: Metrics.section) {
            IconBadge(systemName: "text.viewfinder")
            VStack(alignment: .leading, spacing: 8) {
                Text("첫 구독을 등록해 볼까요?").font(.title.bold()).accessibilityAddTraits(.isHeader)
                Text("웹 결제 화면이나 결제 메일을 캡처해도 날짜와 금액을 찾아 드려요.")
                    .foregroundStyle(.secondary)
            }
            CaptureSteps()
        }
    }

    // MARK: - 3. 알림(맥락 속 권한 요청)

    private var notifications: some View {
        VStack(alignment: .leading, spacing: Metrics.section) {
            VStack(alignment: .leading, spacing: 8) {
                Text("마감 전에 이렇게 알려 드려요").font(.title.bold()).accessibilityAddTraits(.isHeader)
                Text("알림을 켜야 결제되기 전에 놓치지 않아요. 알림 시각과 며칠 전에 알릴지는 설정에서 바꿀 수 있어요.")
                    .foregroundStyle(.secondary)
            }
            NotificationPreview(subscription: nearest)
        }
    }

    /// 방금 등록한 구독 중 가장 가까운 마감. 없으면 예시로 보여 준다
    private var nearest: Subscription? {
        subscriptions.filter { $0.status == .active && Subscription.daysLeft(until: $0.deadline) >= 0 }
            .min { $0.deadline < $1.deadline }
    }

    // MARK: - 아래 버튼

    @ViewBuilder
    private var buttons: some View {
        VStack(spacing: 10) {
            switch step {
            case .welcome:
                Button { step = .first } label: { Text("시작하기").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.prominent)
            case .first:
                PhotosPicker(selection: $photo, matching: .images) {
                    Label(reading ? "읽는 중…" : "스크린샷으로 등록", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.prominent)
                .disabled(reading)
                // 웹 결제 구독(넷플릭스 등)은 캡처할 화면이 마땅치 않아 이름만 고르는 길도 둔다
                Button { pickingService = true } label: { Text("서비스에서 고르기").frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered)
                Button { manual = Draft() } label: { Text("직접 입력").frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered)
                Button { step = .notify } label: { secondaryLabel("나중에 할게요") }
                    .buttonStyle(.borderless)
            case .notify:
                Button {
                    Task {
                        await Reminders.requestAuthorization()
                        await Reminders.reschedule(modelContext)
                        finish()
                    }
                } label: {
                    Label("알림 켜기", systemImage: "bell.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.prominent)
                // 타임라인 구역 제목 "나중에"(그 이후)와 뜻이 달라 별도 문구를 쓴다
                Button(action: finish) { secondaryLabel("나중에 켤게요") }
                    .buttonStyle(.borderless)
            }
        }
    }

    /// 글자만 있는 버튼은 위 버튼에 붙어 보이고 누르기도 어려워, 44pt 높이의 전체 폭으로 둔다(위아래에 여백이 생긴다)
    private func secondaryLabel(_ title: LocalizedStringKey) -> some View {
        Text(title).frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect)
    }

    private func read(_ item: PhotosPickerItem) async {
        reading = true
        defer { reading = false }
        do {
            imported = ImportedDrafts(drafts: try await Draft.imported(fromPhoto: item))
        } catch {
            importFailed = true
        }
    }
}

/// 단계 표시 점. VoiceOver는 "3단계 중 1단계"로 읽는다
private struct StepDots: View {
    let current: Int
    let total: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<total, id: \.self) { i in
                Capsule()
                    .fill(i == current ? Theme.todayPill : Color.secondary.opacity(0.35))
                    .frame(width: i == current ? 20 : 8, height: 8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(total)단계 중 \(current + 1)단계"))
    }
}

/// 실제 알림처럼 보이는 미리보기. 등록한 구독이 없으면 예시 구독으로 보여 준다
private struct NotificationPreview: View {
    let subscription: Subscription?

    var body: some View {
        // 예시는 지역 통화로(한국에서 "$15.49"가 보이지 않게)
        let example = switch Price.defaultCurrency() {
        case "KRW": (name: "넷플릭스", price: "₩17,000")
        case "JPY": (name: "Netflix", price: "¥1,590")
        default: (name: "Netflix", price: "$15.49")
        }
        let name = subscription?.serviceName ?? example.name
        let kind = subscription?.kind ?? .trial
        let price = subscription == nil ? example.price : subscription?.priceText
        // 실제로 처음 오는 알림(월간 갱신은 마감일 하나뿐이라 "3일 남음"을 보여 주면 틀린다)
        let days = subscription.map { s in
            let left = Subscription.daysLeft(until: s.deadline)
            return Reminders.offsets(kind: s.kind, cycle: s.cycle).first { $0 <= left } ?? 0
        } ?? 3
        let t = Reminders.reminderTime
        let time = Calendar.current.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: .now)!
        HStack(alignment: .top, spacing: Metrics.stack) {
            AppMarkImage(size: 38)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text("며칠남았지?").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    Spacer()
                    Text(time.formatted(date: .omitted, time: .shortened)).font(.footnote).foregroundStyle(.secondary)
                }
                Text(verbatim: name).font(.subheadline.weight(.semibold))
                Text(verbatim: Reminders.body(daysLeft: days, kind: kind, price: price))
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .background(Theme.card, in: .rect(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Color("Hairline")))
        // 내용은 그대로 읽고, 무엇인지는 힌트로 알려 준다
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("알림 미리보기"))
    }
}

/// 앱 아이콘 그림(AppMark 에셋)
struct AppMarkImage: View {
    let size: CGFloat

    var body: some View {
        Image("AppMark")
            .resizable()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
