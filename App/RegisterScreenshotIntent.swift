import AppIntents
import SwiftData
import DaysLeftKit
import UserNotifications

/// 단축어용: "스크린샷 찍기" 결과를 받아 앱을 열지 않고 등록한다. 뒷면 탭에 연결해 쓴다.
struct RegisterScreenshotIntent: AppIntent {
    static let title: LocalizedStringResource = "스크린샷으로 구독 등록"
    static let description = IntentDescription("구독 화면 스크린샷을 읽어 해지 마감 알림을 등록합니다.")
    // 등록한 뒤 앱에서 바로 확인하고 고칠 수 있게 앱을 연다. 스크린샷은 이 동작 앞의 '스크린샷 찍기'에서 이미 찍혀 있다
    static let openAppWhenRun = true

    // ponytail: 이미지로만 받는 supportedContentTypes는 iOS 18부터라 쓰지 않는다. 이미지가 아니면 OCR에서 걸러진다.
    @Parameter(title: "스크린샷")
    var screenshot: IntentFile

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let data = screenshot.data
        guard let lines = try? await Task.detached(operation: { try TextRecognizer.recognize(imageData: data) }).value else {
            return .result(dialog: "이미지를 읽지 못했어요. '스크린샷 찍기' 결과를 넘겨 주세요.")
        }

        // 확인 화면 없이 저장하므로 서비스명을 확실히 읽은 항목만 쓴다(후보만 찾은 초안은 이름이 비어 있다)
        let drafts = await Draft.imported(from: lines).filter { !$0.serviceName.isEmpty }
        guard !drafts.isEmpty else {
            return .result(dialog: "구독 정보를 찾지 못했어요. 공유 시트나 앱에서 직접 입력해 주세요.")
        }

        let context = SharedStore.container.mainContext
        let existing = (try? context.fetch(FetchDescriptor<Subscription>())) ?? []
        let calendar = Calendar.current
        let new = drafts.filter { d in
            !existing.contains { $0.serviceName == d.serviceName && calendar.isDate($0.date, inSameDayAs: d.date) }
        }
        guard !new.isEmpty else {
            let same = drafts.count == 1
                ? existing.first { $0.serviceName == drafts[0].serviceName && calendar.isDate($0.date, inSameDayAs: drafts[0].date) } : nil
            AppRouter.shared.request = .init(subscription: same?.uuid)
            return .result(dialog: "이미 등록된 구독이에요.")
        }

        let saved = new.map { $0.save(in: context) }
        try context.save()
        // 하나면 그 구독의 상세 화면을, 여러 개면 오늘 탭을 연다. 구독 객체는 기다리기 전에 읽어 둔다(SwiftData 분리 크래시)
        AppRouter.shared.request = .init(subscription: saved.count == 1 ? saved[0].uuid : nil)
        await Reminders.reschedule(context)

        let summary = new.map { d in
            let deadline = Subscription.deadline(for: d.date, store: d.store).formatted(.dateTime.month().day())
            return String(localized: "\(d.serviceName): \(deadline)까지 해지하세요")
        }
        // 단축어는 권한 창을 띄울 수 없으므로, 알림이 꺼져 있으면 앱에서 켜도록 알린다
        let status = await Reminders.authorizationStatus()
        let allowed = Reminders.enabled && (status == .authorized || status == .provisional || status == .ephemeral)
        let warning = allowed ? "" : "\n" + String(localized: "알림이 꺼져 있어요. 앱을 열어 알림을 켜 주세요.")
        return .result(dialog: "\(summary.joined(separator: "\n"))\(warning)")
    }
}

struct DaysLeftShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: RegisterScreenshotIntent(),
                    phrases: ["\(.applicationName) 스크린샷 등록"],
                    shortTitle: "스크린샷 등록",
                    systemImageName: "text.viewfinder")
    }
}
