import SwiftUI

/// 뒷면 탭으로 등록하는 방법. 단축어는 앱에 넣어 둔 파일로 추가하고, 뒷면 탭 연결은 iOS가 앱에 허용하지 않아 사용자가 한다.
struct BackTapGuideView: View {
    @Environment(\.dismiss) private var dismiss
    // tools/make-shortcut.py로 만들고 서명한 파일
    private let shortcutFile = Bundle.main.url(forResource: "Trial Alarm 등록", withExtension: "shortcut")

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("구독 화면에서 휴대폰 뒷면을 두 번 두드리면 앱을 열지 않고 바로 등록돼요. 스크린샷은 사진 앱에 저장되지 않아요.")
                }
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
                Section("2. 뒷면 탭에 연결하기") {
                    Label("설정 › 손쉬운 사용 › 터치 › 뒷면 탭", systemImage: "gearshape")
                    Label("'이중 탭'에서 'Trial Alarm 등록'을 골라요.", systemImage: "hand.tap")
                }
            }
            .navigationTitle("뒷면 탭으로 등록")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } }
            }
        }
    }
}
