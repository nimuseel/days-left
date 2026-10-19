import Foundation

/// 서비스 분야. 앱 아이콘이 없는 서비스는 분야별 기호(SF Symbols)와 색으로 구별한다.
public enum ServiceCategory: String, CaseIterable, Codable, Sendable {
    case video, music, ai, cloud, education, reading, shopping, delivery, productivity, design,
         gaming, fitness, wellness, news, social, security, membership

    /// SF Symbols 이름(테스트에서 실제로 있는지 확인한다)
    public var symbol: String {
        switch self {
        case .video: "play.tv.fill"
        case .music: "music.note"
        case .ai: "sparkles"
        case .cloud: "icloud.fill"
        case .education: "graduationcap.fill"
        case .reading: "book.fill"
        case .shopping: "bag.fill"
        case .delivery: "takeoutbag.and.cup.and.straw.fill"
        case .productivity: "doc.text.fill"
        case .design: "paintpalette.fill"
        case .gaming: "gamecontroller.fill"
        case .fitness: "figure.run"
        case .wellness: "leaf.fill"
        case .news: "newspaper.fill"
        case .social: "person.2.fill"
        case .security: "lock.shield.fill"
        case .membership: "star.circle.fill"
        }
    }

    /// 아이콘 색 팔레트(앱의 Theme.monogram, 8색) 번호
    public var colorIndex: Int {
        switch self {
        case .video, .delivery: 0
        case .music, .wellness: 1
        case .reading, .news, .membership: 2
        case .cloud, .social: 3
        case .ai: 4
        case .education, .fitness: 5
        case .shopping, .design: 6
        case .productivity, .gaming, .security: 7
        }
    }
}

/// 직접 입력할 때 고르는 서비스 목록(지역별)과 서비스 이름 → 분야.
/// ponytail: 이름과 분야만 둔다. 해지 페이지 URL은 확인된 것부터 추가한다.
public enum Presets {
    typealias Entry = (name: String, category: ServiceCategory)

    static let korea: [Entry] = [
        ("쿠팡", .membership), ("배달의민족", .delivery), ("요기요", .delivery), ("네이버", .membership),
        ("컬리", .membership), ("T 우주", .membership),
        ("유튜브", .video), ("넷플릭스", .video), ("티빙", .video), ("웨이브", .video), ("쿠팡플레이", .video),
        ("디즈니+", .video), ("왓챠", .video), ("라프텔", .video), ("애플 TV", .video),
        ("멜론", .music), ("지니뮤직", .music), ("플로", .music), ("벅스", .music), ("스포티파이", .music), ("애플 뮤직", .music),
        ("밀리의 서재", .reading), ("리디", .reading), ("윌라", .reading), ("예스24", .reading),
        ("카카오톡", .social),
        ("클래스101", .education), ("듀오링고", .education), ("스픽", .education), ("말해보카", .education),
        ("ChatGPT", .ai), ("Claude", .ai), ("Gemini", .ai), ("Copilot", .ai), ("Perplexity", .ai),
        ("노션", .productivity), ("Microsoft 365", .productivity), ("어도비", .design), ("캔바", .design),
        ("구글 원", .cloud), ("iCloud", .cloud), ("네이버 MYBOX", .cloud), ("드롭박스", .cloud),
        ("X", .social), ("링크드인", .social), ("디스코드", .social),
        ("닌텐도 스위치 온라인", .gaming), ("PlayStation Plus", .gaming), ("Xbox Game Pass", .gaming), ("Apple Arcade", .gaming),
        ("Apple One", .membership), ("NordVPN", .security),
    ]

    static let japan: [Entry] = [
        ("Amazonプライム", .membership), ("楽天市場", .membership), ("Uber", .delivery), ("出前館", .delivery),
        ("U-NEXT", .video), ("Netflix", .video), ("YouTube", .video), ("Hulu", .video), ("Disney+", .video),
        ("ABEMA", .video), ("DMM TV", .video), ("dアニメストア", .video), ("Lemino", .video),
        ("FOD", .video), ("TELASA", .video), ("DAZN", .video), ("Apple TV", .video),
        ("Spotify", .music), ("Apple Music", .music), ("LINE MUSIC", .music), ("AWA", .music), ("Amazon Music", .music),
        ("Kindle Unlimited", .reading), ("Audible", .reading), ("楽天マガジン", .reading), ("dマガジン", .reading),
        ("LINE", .social), ("X", .social),
        ("スタディサプリ", .education), ("Duolingo", .education),
        ("ChatGPT", .ai), ("Claude", .ai), ("Gemini", .ai),
        ("Notion", .productivity), ("Microsoft 365", .productivity), ("Adobe", .design), ("Canva", .design),
        ("Google One", .cloud), ("iCloud", .cloud),
        ("Nintendo Switch Online", .gaming), ("PlayStation Plus", .gaming), ("Xbox Game Pass", .gaming), ("Apple Arcade", .gaming),
    ]

    static let global: [Entry] = [
        ("Netflix", .video), ("Disney+", .video), ("Hulu", .video), ("HBO Max", .video), ("Paramount+", .video), ("Peacock", .video),
        ("Apple TV", .video), ("Amazon Prime", .membership), ("YouTube", .video), ("YouTube TV", .video), ("Crunchyroll", .video),
        ("Spotify", .music), ("Apple Music", .music), ("Amazon Music", .music), ("Tidal", .music), ("SiriusXM", .music),
        ("Audible", .reading), ("Kindle Unlimited", .reading), ("Scribd", .reading),
        ("ChatGPT", .ai), ("Claude", .ai), ("Gemini", .ai), ("Copilot", .ai),
        ("Perplexity", .ai), ("Midjourney", .ai),
        ("Notion", .productivity), ("Microsoft 365", .productivity), ("Evernote", .productivity), ("Todoist", .productivity),
        ("Adobe Creative Cloud", .design), ("Canva", .design), ("Figma", .design),
        ("Google One", .cloud), ("iCloud", .cloud), ("Dropbox", .cloud),
        ("1Password", .security), ("NordVPN", .security), ("ExpressVPN", .security),
        ("Duolingo", .education), ("Babbel", .education), ("MasterClass", .education), ("Coursera", .education),
        ("Headspace", .wellness), ("Calm", .wellness),
        ("Strava", .fitness), ("Peloton", .fitness), ("Fitbit", .fitness),
        ("The New York Times", .news), ("The Washington Post", .news), ("Medium", .news),
        ("LinkedIn", .social), ("X", .social), ("Discord", .social),
        ("Xbox Game Pass", .gaming), ("PlayStation Plus", .gaming), ("Nintendo Switch Online", .gaming), ("Apple Arcade", .gaming),
        ("Apple One", .membership), ("DoorDash", .delivery), ("Uber", .delivery),
        ("Instacart", .delivery), ("Walmart", .membership),
    ]

    static func entries(region: String?) -> [Entry] {
        switch region {
        case "KR": korea
        case "JP": japan
        default: global
        }
    }

    public static func services(region: String? = Locale.current.region?.identifier) -> [String] {
        entries(region: region).map(\.name)
    }

    /// 프리셋(플랜 이름 포함)에 있으면 그 분야, 없으면 이름의 키워드로 추측한다(모르면 nil → 첫 글자 아이콘)
    public static func category(for name: String) -> ServiceCategory? {
        if let preset = presetName(for: name), let entry = (korea + japan + global).first(where: { $0.name == preset }) {
            return entry.category
        }
        let lower = name.trimmingCharacters(in: .whitespaces).lowercased()
        return keywords.first { pair in pair.words.contains { lower.contains($0) } }?.category
    }

    /// 프리셋 이름 → 앱에 넣은 실제 앱 아이콘(App/Shared/Logos.xcassets, tools/fetch-logos.py로 받는다).
    /// 대표 앱이 없는 서비스(iCloud+, Apple One, Microsoft 365, Adobe 등)는 넣지 않고 분야 기호를 쓴다
    static let logos: [String: String] = [
        // 한국
        "쿠팡": "coupang", "배달의민족": "baemin", "요기요": "yogiyo", "네이버": "naver", "컬리": "kurly",
        "유튜브": "youtube", "넷플릭스": "netflix", "티빙": "tving", "웨이브": "wavve", "쿠팡플레이": "coupangplay",
        "디즈니+": "disneyplus", "왓챠": "watcha", "라프텔": "laftel", "애플 TV": "appletv",
        "멜론": "melon", "지니뮤직": "genie", "플로": "flo", "벅스": "bugs", "스포티파이": "spotify", "애플 뮤직": "applemusic",
        "밀리의 서재": "millie", "리디": "ridi", "윌라": "welaaa", "예스24": "yes24",
        "카카오톡": "kakaotalk", "클래스101": "class101", "듀오링고": "duolingo", "스픽": "speak", "말해보카": "malhaevoca",
        "노션": "notion", "캔바": "canva", "구글 원": "googleone", "네이버 MYBOX": "mybox", "드롭박스": "dropbox",
        "링크드인": "linkedin", "디스코드": "discord", "닌텐도 스위치 온라인": "nso",
        // 일본
        "Amazonプライム": "amazon", "楽天市場": "rakuten", "出前館": "demaecan", "U-NEXT": "unext",
        "ABEMA": "abema", "DMM TV": "dmmtv", "dアニメストア": "danime", "Lemino": "lemino", "FOD": "fod",
        "TELASA": "telasa", "DAZN": "dazn", "LINE MUSIC": "linemusic", "AWA": "awa", "楽天マガジン": "rakutenmagazine",
        "dマガジン": "dmagazine", "LINE": "line", "スタディサプリ": "studysapuri",
        // 여러 지역 공통
        "Netflix": "netflix", "YouTube": "youtube", "Hulu": "hulu", "Disney+": "disneyplus", "Apple TV": "appletv",
        "HBO Max": "hbomax", "Paramount+": "paramount", "Peacock": "peacock", "Amazon Prime": "amazon", "YouTube TV": "youtubetv",
        "Crunchyroll": "crunchyroll", "Spotify": "spotify", "Apple Music": "applemusic", "Amazon Music": "amazonmusic",
        "Tidal": "tidal", "SiriusXM": "siriusxm", "Audible": "audible", "Kindle Unlimited": "kindle", "Scribd": "scribd",
        "ChatGPT": "chatgpt", "Claude": "claude", "Gemini": "gemini", "Copilot": "copilot",
        "Perplexity": "perplexity", "Notion": "notion", "Evernote": "evernote", "Todoist": "todoist", "Canva": "canva",
        "Figma": "figma", "Google One": "googleone", "Dropbox": "dropbox", "1Password": "onepassword", "NordVPN": "nordvpn",
        "ExpressVPN": "expressvpn", "Duolingo": "duolingo", "Babbel": "babbel", "MasterClass": "masterclass",
        "Coursera": "coursera", "Headspace": "headspace", "Calm": "calm", "Strava": "strava", "Peloton": "peloton",
        "Fitbit": "fitbit", "The New York Times": "nyt", "The Washington Post": "wapo", "Medium": "medium",
        "LinkedIn": "linkedin", "X": "x", "Discord": "discord", "Nintendo Switch Online": "nso",
        "PlayStation Plus": "playstation", "Xbox Game Pass": "xbox", "Uber": "uber", "DoorDash": "doordash",
        "Instacart": "instacart", "Walmart": "walmart",
    ]

    /// 그 서비스의 앱 아이콘 에셋 이름(프리셋이 아니거나 대표 앱이 없으면 nil)
    public static func logo(for name: String) -> String? {
        presetName(for: name).flatMap { logos[$0] }
    }

    /// 프리셋은 서비스 이름만 둔다. 스크린샷·영수증에서 읽은 "ChatGPT Plus", "ABEMAプレミアム"처럼 플랜이 붙은 이름은
    /// 끝의 플랜 단어를 떼어 가며 프리셋을 찾는다(대소문자 무시). "Disney+"처럼 이름 자체에 붙은 것은 먼저 그대로 찾는다
    static func presetName(for name: String) -> String? {
        var candidate = name.trimmingCharacters(in: .whitespaces)
        while !candidate.isEmpty {
            if let hit = allNames.first(where: { $0.caseInsensitiveCompare(candidate) == .orderedSame }) { return hit }
            let lower = candidate.lowercased()
            guard let word = planWords.first(where: { lower.hasSuffix($0) }) else { return nil }
            candidate = String(candidate.dropLast(word.count)).trimmingCharacters(in: .whitespaces)
        }
        return nil
    }

    static let allNames = (korea + japan + global).map(\.name)
    static let planWords = [" plus", " pro", " max", " premium", " advanced", " ultra", " nitro", " unlimited", " lite",
                            " membership", "+", " 플러스", " 프리미엄", " 멤버십", "プレミアム", "プラス"]

    static let keywords: [(category: ServiceCategory, words: [String])] = [
        (.ai, ["gpt", "claude", "gemini", "copilot", "perplexity", "ai ", " ai"]),
        (.music, ["music", "뮤직", "ミュージック", "음악", "audio", "radio", "spotify", "멜론"]),
        (.video, ["tv", "티비", "video", "비디오", "movie", "영화", "anime", "애니", "アニメ", "netflix", "넷플릭스", "watch", "stream", "프라임 비디오"]),
        (.reading, ["book", "북", "kindle", "audible", "magazine", "マガジン", "웹툰", "만화", "マンガ"]),
        (.cloud, ["cloud", "클라우드", "drive", "드라이브", "storage", "box"]),
        (.education, ["class", "클래스", "learn", "영어", "english", "study", "スタディ", "academy", "course"]),
        (.gaming, ["game", "게임", "ゲーム", "play"]),
        (.fitness, ["fit", "gym", "run", "운동", "フィット"]),
        (.wellness, ["meditat", "명상", "sleep", "수면", "calm"]),
        (.news, ["news", "뉴스", "times", "post", "신문", "新聞"]),
        (.delivery, ["배달", "delivery", "eats", "dash", "フード"]),
        (.security, ["vpn", "password", "비밀번호", "security"]),
        (.design, ["adobe", "어도비", "design", "디자인", "photo", "사진"]),
        (.productivity, ["office", "notion", "노션", "note", "노트", "pdf", "todo"]),
        (.shopping, ["shop", "쇼핑", "mall", "마트", "store"]),
        (.membership, ["멤버십", "membership", "プレミアム", "prime", "plus", "플러스", "pass", "패스"]),
    ]
}

/// 사용자가 고른 아이콘. 저장할 때 "symbol:<SF Symbols 이름>" 또는 "text:<이모지·글자>"로 인코딩한다
/// (글자 "A"와 기호 이름을 구별하려고 접두어를 붙인다).
public enum ServiceIconChoice: Equatable, Sendable {
    case symbol(String)
    case text(String)

    public init?(encoded: String?) {
        guard let encoded else { return nil }
        if encoded.hasPrefix("symbol:") { self = .symbol(String(encoded.dropFirst(7))) }
        else if encoded.hasPrefix("text:"), encoded.count > 5 { self = .text(String(encoded.dropFirst(5))) }
        else { return nil }
    }

    public var encoded: String {
        switch self {
        case .symbol(let name): "symbol:\(name)"
        case .text(let text): "text:\(text)"
        }
    }

    /// 아이콘 고르기 화면의 기호 목록(분야 기호 + 자주 쓰는 기호)
    public static let pickerSymbols: [String] = {
        let extras = ["film.fill", "headphones", "mic.fill", "brain.head.profile", "externaldrive.fill", "character.book.closed.fill",
                      "cart.fill", "fork.knife", "cup.and.saucer.fill", "pencil.and.ruler.fill", "camera.fill", "dumbbell.fill",
                      "heart.fill", "bubble.left.and.bubble.right.fill", "car.fill", "airplane", "house.fill", "creditcard.fill",
                      "wifi", "phone.fill", "pawprint.fill", "gift.fill", "app.fill"]
        return ServiceCategory.allCases.map(\.symbol) + extras
    }()
}
