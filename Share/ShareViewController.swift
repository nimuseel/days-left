import SwiftUI
import DaysLeftKit
import UIKit
import UniformTypeIdentifiers

/// 공유 시트로 받은 스크린샷이나 텍스트를 읽어 앱을 열지 않고 바로 등록한다.
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        Task { await load() }
    }

    private func load() async {
        let drafts: [Draft]
        do {
            drafts = try await readSharedItem()
        } catch {
            drafts = [Draft()]  // 읽지 못하면 직접 입력으로 이어 간다
        }
        let root = ShareRoot(drafts: drafts) { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: nil)
        }
        .modelContainer(SharedStore.container)
        .fontDesign(.rounded)

        let host = UIHostingController(rootView: root)
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
    }

    private func readSharedItem() async throws -> [Draft] {
        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }

        if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }) {
            let item = try await provider.loadItem(forTypeIdentifier: UTType.image.identifier)
            let data: Data? = switch item {
            case let url as URL: try Data(contentsOf: url)
            case let data as Data: data
            case let image as UIImage: image.pngData()
            default: nil
            }
            guard let data else { throw TextRecognizer.Failure.unreadableImage }
            // 원본 이미지는 저장하지 않고 OCR 결과만 쓴다
            let lines = try await Task.detached { try TextRecognizer.recognize(imageData: data) }.value
            return await Draft.imported(from: lines)
        }

        if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) }),
           let text = try await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
            return await Draft.imported(fromText: text)
        }
        throw TextRecognizer.Failure.unreadableImage
    }
}

/// 저장하면 공유 창이 그냥 닫혀 등록됐는지 알 수 없었다. "등록했어요"를 잠깐 보여 주고 닫는다.
private struct ShareRoot: View {
    let drafts: [Draft]
    let complete: () -> Void
    @State private var saved = false

    var body: some View {
        if saved {
            VStack(spacing: Metrics.stack) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(Theme.todayPill)
                    .accessibilityHidden(true)
                Text("등록했어요").font(.title3.bold())
                Text("마감 전에 알려 드릴게요.").foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppBackground())
            .task {
                try? await Task.sleep(for: .seconds(1.2))
                complete()
            }
        } else {
            // 저장하면 onSaved가 onDone보다 먼저 불린다. 저장했으면 확인 화면을 보여 준 뒤 닫는다
            ImportFlowView(drafts: drafts, onDone: { if !saved { complete() } }, onSaved: { saved = true })
        }
    }
}
