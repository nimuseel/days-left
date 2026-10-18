import Foundation

/// 직접 입력할 때 고르는 웹 결제 서비스. X·Reddit 조사에서 자주 언급된 서비스 위주.
/// ponytail: 이름만 둔다. 해지 페이지 URL은 3단계(알림 액션)에서 확인해 추가한다.
public enum Presets {
    static let byRegion: [String: [String]] = [
        "KR": ["쿠팡 와우", "배민클럽", "네이버플러스 멤버십", "유튜브 프리미엄", "넷플릭스", "티빙", "멜론", "X 프리미엄", "Adobe"],
        "JP": ["Amazonプライム", "U-NEXT", "Netflix", "YouTube Premium", "Spotify", "Adobe", "ChatGPT Plus", "X Premium"],
    ]
    static let fallback = ["Adobe", "Duolingo", "Canva", "ChatGPT Plus", "Spotify", "Netflix", "Amazon Prime", "YouTube Premium", "X Premium"]

    public static func services(region: String? = Locale.current.region?.identifier) -> [String] {
        region.flatMap { byRegion[$0] } ?? fallback
    }
}
