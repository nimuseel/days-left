import SwiftData
import SwiftUI
import UserNotifications

/// 설정: 알림 상태·시각, 앱 언어, 뒷면 탭 안내
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.modelContext) private var modelContext
    @State private var status: UNAuthorizationStatus?
    @State private var time: Date
    @State private var showingBackTapGuide = false

    init() {
        let t = Reminders.reminderTime
        _time = State(initialValue: Calendar.current.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: .now)!)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent {
                        switch status {
                        case .denied: Text("꺼짐").foregroundStyle(Theme.urgent)
                        case .notDetermined: Text("아직 허용 안 함")
                        case .none: EmptyView()
                        default: Text("켜짐")
                        }
                    } label: {
                        Label("알림", systemImage: "bell")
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
                } header: {
                    Text("알림")
                } footer: {
                    Text("마감 알림을 이 시각에 보내요.")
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
            .task { status = await Reminders.authorizationStatus() }
            .onChange(of: time) { _, new in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: new)
                Reminders.defaults.set(parts.hour, forKey: Reminders.hourKey)
                Reminders.defaults.set(parts.minute, forKey: Reminders.minuteKey)
                Task { await Reminders.reschedule(modelContext) }
            }
        }
    }
}
