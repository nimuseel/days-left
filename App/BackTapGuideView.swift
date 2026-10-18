import SwiftUI

/// 뒷면 탭으로 등록하는 단축어 만드는 방법. 단축어는 앱이 대신 만들 수 없어 사용자가 직접 만든다.
struct BackTapGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("구독 화면에서 휴대폰 뒷면을 두 번 두드리면 앱을 열지 않고 바로 등록돼요. 스크린샷은 사진 앱에 저장되지 않아요.")
                }
                Section("1. 단축어 만들기") {
                    Label("단축어 앱에서 새 단축어를 만들어요.", systemImage: "plus.square")
                    Label("'스크린샷 찍기' 동작을 추가해요.", systemImage: "camera.viewfinder")
                    Label("'스크린샷으로 구독 등록'(Trial Alarm) 동작을 추가해요.", systemImage: "text.viewfinder")
                    Button("단축어 앱 열기") { openURL(URL(string: "shortcuts://")!) }
                }
                Section("2. 뒷면 탭에 연결하기") {
                    Label("설정 › 손쉬운 사용 › 터치 › 뒷면 탭", systemImage: "gearshape")
                    Label("'이중 탭'에서 방금 만든 단축어를 골라요.", systemImage: "hand.tap")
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
