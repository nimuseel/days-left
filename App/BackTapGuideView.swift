import SwiftUI

/// 뒷면 탭으로 등록하는 방법. 단축어는 앱에 넣어 둔 파일로 추가하고, 뒷면 탭 연결은 iOS가 앱에 허용하지 않아 사용자가 한다.
struct BackTapGuideView: View {
    @Environment(\.dismiss) private var dismiss
    // 단축어 이름은 파일 이름으로 정해지므로, 언어별 앱 이름과 같은 이름의 파일을 고른다(tools/make-shortcut.py)
    private let shortcutName = Bundle.main.localizedInfoDictionary?["CFBundleDisplayName"] as? String
        ?? Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String ?? "며칠남았지?"
    // 한글 파일 이름은 번들에서 자모가 분리된 형태(NFD)로 저장돼 url(forResource:)로 못 찾는다.
    // String ==는 정규화 형태가 달라도 같은 글자로 보므로 목록에서 비교해 찾는다.
    private var shortcutFile: URL? {
        Bundle.main.urls(forResourcesWithExtension: "shortcut", subdirectory: nil)?
            .first { $0.deletingPathExtension().lastPathComponent == shortcutName }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("구독 화면에서 휴대폰 뒷면을 두드리면 바로 등록되고, 앱이 열려 등록한 구독을 보여 줘요. 스크린샷은 사진 앱에 저장되지 않아요.")
                }
                .listRowBackground(Theme.card)
                Section {
                    if let shortcutFile {
                        ShareLink(item: shortcutFile) {
                            Label("단축어 추가", systemImage: "square.and.arrow.down")
                        }
                    }
                } header: {
                    Text("1. 단축어 추가하기")
                } footer: {
                    Text("공유 창에서 '단축어'를 고른 뒤 '단축어 추가'를 누르세요. 안 되면 단축어 앱에서 '스크린샷 찍기'와 '스크린샷으로 구독 등록' 동작으로 직접 만들 수 있어요.")
                }
                .listRowBackground(Theme.card)
                Section {
                    Label("설정 › 손쉬운 사용 › 터치 › 뒷면 탭", systemImage: "gearshape")
                    Label("'삼중 탭'에서 '\(shortcutName)' 단축어를 골라요.", systemImage: "hand.tap")
                } header: {
                    Text("2. 뒷면 탭에 연결하기")
                } footer: {
                    Text("'이중 탭'은 휴대폰을 내려놓거나 쥘 때 잘못 실행되기 쉬워요.")
                }
                .listRowBackground(Theme.card)
                Section("뒷면 탭 대신") {
                    Label("제어 센터: 편집 › 컨트롤 추가 › 단축어", systemImage: "switch.2")
                    Label("동작 버튼(지원 기기): 설정 › 동작 버튼 › 단축어", systemImage: "button.horizontal.top.press")
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("뒷면 탭으로 등록")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } }
            }
        }
    }
}
