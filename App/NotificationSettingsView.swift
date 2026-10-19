import SwiftData
import SwiftUI
import DaysLeftKit
import UserNotifications

/// 알림 설정: 켜기/끄기·시각, 구독 종류별 알림 시점
struct NotificationSettingsView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.modelContext) private var modelContext
    @State private var status: UNAuthorizationStatus?
    @State private var time: Date
    @AppStorage(Reminders.enabledKey, store: Reminders.defaults) private var enabled = true
    /// 종류별로 고른 시점(offsetsKey → 마감 n일 전)
    @State private var offsets: [String: [Int]]

    /// 종류마다 고를 수 있는 시점. 월간은 다음 결제까지 한 달이라 일주일 전까지만 둔다
    private static let kinds: [(title: LocalizedStringKey, icon: String, kind: Subscription.Kind, cycle: Subscription.Cycle?, choices: [Int])] = [
        ("무료 체험", "gift", .trial, nil, [7, 3, 1, 0]),
        ("월간 갱신", "arrow.clockwise", .renewal, .monthly, [7, 3, 1, 0]),
        ("연간 갱신", "calendar", .renewal, .yearly, [30, 14, 7, 3, 1, 0]),
    ]

    init() {
        let t = Reminders.reminderTime
        _time = State(initialValue: Calendar.current.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: .now)!)
        _offsets = State(initialValue: Dictionary(uniqueKeysWithValues: Self.kinds.map {
            (Reminders.offsetsKey(kind: $0.kind, cycle: $0.cycle), Reminders.offsets(kind: $0.kind, cycle: $0.cycle))
        }))
    }

    var body: some View {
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
            } footer: {
                enabled ? Text("마감 알림을 이 시각에 보내요.") : Text("마감 알림을 보내지 않아요. 등록한 구독은 그대로 남아 있어요.")
            }
            .listRowBackground(Theme.card)

            ForEach(Self.kinds.indices, id: \.self) { i in
                let item = Self.kinds[i]
                let key = Reminders.offsetsKey(kind: item.kind, cycle: item.cycle)
                Section {
                    ForEach(item.choices, id: \.self) { days in
                        choice(days, key: key)
                    }
                } header: {
                    // 기본 머리글(작은 회색 대문자)은 잘 안 보여 본문 굵기로 키운다
                    Label(item.title, systemImage: item.icon)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .textCase(nil)
                        .accessibilityAddTraits(.isHeader)
                } footer: {
                    if offsets[key, default: []].count == 1 { Text("하나는 남겨 둬야 해요.") }
                }
                .disabled(!enabled)
                .listRowBackground(Theme.card)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppBackground())
        .navigationTitle("알림")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            status = await Reminders.authorizationStatus()
            #if DEBUG
            // 스토어 스크린샷용: 시뮬레이터는 알림 권한을 미리 줄 수 없어 허용된 화면으로 보여 준다
            if CommandLine.arguments.contains("-seedSamples") { status = .authorized }
            #endif
        }
        .onChange(of: time) { _, new in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: new)
            Reminders.defaults.set(parts.hour, forKey: Reminders.hourKey)
            Reminders.defaults.set(parts.minute, forKey: Reminders.minuteKey)
            Task { await Reminders.reschedule(modelContext) }
        }
        .onChange(of: enabled) { Task { await Reminders.reschedule(modelContext) } }
    }

    private func choice(_ days: Int, key: String) -> some View {
        let selected = offsets[key, default: []]
        let isOn = selected.contains(days)
        return Button {
            // 큰 수부터 저장한다(가장 먼저 오는 알림이 앞)
            offsets[key] = (isOn ? selected.filter { $0 != days } : selected + [days]).sorted(by: >)
            Reminders.defaults.set(offsets[key], forKey: key)
            Task { await Reminders.reschedule(modelContext) }
        } label: {
            OffsetRow(days: days, isOn: isOn)
        }
        // 하나는 남겨 둔다(알림이 하나도 없다는 걸 사용자가 알기 어렵다)
        .disabled(isOn && selected.count == 1)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// 알림 시점 한 줄. 글자색을 고정하면 비활성화돼도 눌리는 것처럼 보여서, 비활성화되면 흐리게 그린다
private struct OffsetRow: View {
    let days: Int
    let isOn: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack {
            days == 0 ? Text("마감일") : Text("마감 \(days)일 전")
            Spacer()
            if isOn { Image(systemName: "checkmark").foregroundStyle(isEnabled ? Theme.prominent : Color.secondary) }
        }
        .foregroundStyle(isEnabled ? .primary : .secondary)
        .contentShape(.rect)
    }
}
