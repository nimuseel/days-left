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
        ("쿠팡 와우", .membership), ("배민클럽", .delivery), ("요기패스X", .delivery), ("네이버플러스 멤버십", .membership),
        ("컬리멤버스", .membership), ("우주패스", .membership),
        ("유튜브 프리미엄", .video), ("넷플릭스", .video), ("티빙", .video), ("웨이브", .video), ("쿠팡플레이", .video),
        ("디즈니+", .video), ("왓챠", .video), ("라프텔", .video), ("애플 TV+", .video),
        ("멜론", .music), ("지니뮤직", .music), ("플로", .music), ("벅스", .music), ("스포티파이", .music), ("애플 뮤직", .music),
        ("밀리의 서재", .reading), ("리디 셀렉트", .reading), ("윌라", .reading), ("예스24 북클럽", .reading),
        ("카카오 이모티콘 플러스", .social),
        ("클래스101+", .education), ("듀오링고", .education), ("스픽", .education), ("말해보카", .education),
        ("ChatGPT Plus", .ai), ("Claude Pro", .ai), ("Gemini Advanced", .ai), ("Copilot Pro", .ai), ("Perplexity Pro", .ai),
        ("노션", .productivity), ("Microsoft 365", .productivity), ("어도비", .design), ("캔바", .design),
        ("구글 원", .cloud), ("iCloud+", .cloud), ("네이버 MYBOX", .cloud), ("드롭박스", .cloud),
        ("X 프리미엄", .social), ("링크드인 프리미엄", .social), ("디스코드 니트로", .social),
        ("닌텐도 스위치 온라인", .gaming), ("PlayStation Plus", .gaming), ("Xbox Game Pass", .gaming), ("Apple Arcade", .gaming),
        ("Apple One", .membership), ("NordVPN", .security),
    ]

    static let japan: [Entry] = [
        ("Amazonプライム", .membership), ("楽天プレミアム", .membership), ("Uber One", .delivery), ("出前館", .delivery),
        ("U-NEXT", .video), ("Netflix", .video), ("YouTube Premium", .video), ("Hulu", .video), ("Disney+", .video),
        ("ABEMAプレミアム", .video), ("DMM TV", .video), ("dアニメストア", .video), ("Leminoプレミアム", .video),
        ("FODプレミアム", .video), ("TELASA", .video), ("DAZN", .video), ("Apple TV+", .video),
        ("Spotify", .music), ("Apple Music", .music), ("LINE MUSIC", .music), ("AWA", .music), ("Amazon Music Unlimited", .music),
        ("Kindle Unlimited", .reading), ("Audible", .reading), ("楽天マガジン", .reading), ("dマガジン", .reading),
        ("LINEスタンプ プレミアム", .social), ("X Premium", .social),
        ("スタディサプリ", .education), ("Duolingo", .education),
        ("ChatGPT Plus", .ai), ("Claude Pro", .ai), ("Gemini Advanced", .ai),
        ("Notion", .productivity), ("Microsoft 365", .productivity), ("Adobe", .design), ("Canva", .design),
        ("Google One", .cloud), ("iCloud+", .cloud),
        ("Nintendo Switch Online", .gaming), ("PlayStation Plus", .gaming), ("Xbox Game Pass", .gaming), ("Apple Arcade", .gaming),
    ]

    static let global: [Entry] = [
        ("Netflix", .video), ("Disney+", .video), ("Hulu", .video), ("HBO Max", .video), ("Paramount+", .video), ("Peacock", .video),
        ("Apple TV+", .video), ("Amazon Prime", .membership), ("YouTube Premium", .video), ("YouTube TV", .video), ("Crunchyroll", .video),
        ("Spotify", .music), ("Apple Music", .music), ("Amazon Music Unlimited", .music), ("Tidal", .music), ("SiriusXM", .music),
        ("Audible", .reading), ("Kindle Unlimited", .reading), ("Scribd", .reading),
        ("ChatGPT Plus", .ai), ("Claude Pro", .ai), ("Gemini Advanced", .ai), ("Copilot Pro", .ai),
        ("Perplexity Pro", .ai), ("Midjourney", .ai),
        ("Notion", .productivity), ("Microsoft 365", .productivity), ("Evernote", .productivity), ("Todoist", .productivity),
        ("Adobe Creative Cloud", .design), ("Canva", .design), ("Figma", .design),
        ("Google One", .cloud), ("iCloud+", .cloud), ("Dropbox", .cloud),
        ("1Password", .security), ("NordVPN", .security), ("ExpressVPN", .security),
        ("Duolingo", .education), ("Babbel", .education), ("MasterClass", .education), ("Coursera Plus", .education),
        ("Headspace", .wellness), ("Calm", .wellness),
        ("Strava", .fitness), ("Peloton", .fitness), ("Fitbit Premium", .fitness),
        ("The New York Times", .news), ("The Washington Post", .news), ("Medium", .news),
        ("LinkedIn Premium", .social), ("X Premium", .social), ("Discord Nitro", .social),
        ("Xbox Game Pass", .gaming), ("PlayStation Plus", .gaming), ("Nintendo Switch Online", .gaming), ("Apple Arcade", .gaming),
        ("Apple One", .membership), ("DoorDash DashPass", .delivery), ("Uber One", .delivery),
        ("Instacart+", .delivery), ("Walmart+", .membership),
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

    /// 프리셋에 있으면 그 분야, 없으면 이름의 키워드로 추측한다(모르면 nil → 첫 글자 아이콘)
    public static func category(for name: String) -> ServiceCategory? {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        for entry in korea + japan + global where entry.name.caseInsensitiveCompare(trimmed) == .orderedSame {
            return entry.category
        }
        let lower = trimmed.lowercased()
        return keywords.first { pair in pair.words.contains { lower.contains($0) } }?.category
    }

    /// 프리셋 이름 → 앱에 넣은 실제 앱 아이콘(App/Shared/Logos.xcassets, tools/fetch-logos.py로 받는다).
    /// 대표 앱이 없는 서비스(iCloud+, Apple One, Microsoft 365, Adobe 등)는 넣지 않고 분야 기호를 쓴다
    static let logos: [String: String] = [
        // 한국
        "쿠팡 와우": "coupang", "배민클럽": "baemin", "요기패스X": "yogiyo", "네이버플러스 멤버십": "naver", "컬리멤버스": "kurly",
        "유튜브 프리미엄": "youtube", "넷플릭스": "netflix", "티빙": "tving", "웨이브": "wavve", "쿠팡플레이": "coupangplay",
        "디즈니+": "disneyplus", "왓챠": "watcha", "라프텔": "laftel", "애플 TV+": "appletv",
        "멜론": "melon", "지니뮤직": "genie", "플로": "flo", "벅스": "bugs", "스포티파이": "spotify", "애플 뮤직": "applemusic",
        "밀리의 서재": "millie", "리디 셀렉트": "ridi", "윌라": "welaaa", "예스24 북클럽": "yes24",
        "카카오 이모티콘 플러스": "kakaotalk", "클래스101+": "class101", "듀오링고": "duolingo", "스픽": "speak", "말해보카": "malhaevoca",
        "노션": "notion", "캔바": "canva", "구글 원": "googleone", "네이버 MYBOX": "mybox", "드롭박스": "dropbox",
        "X 프리미엄": "x", "링크드인 프리미엄": "linkedin", "디스코드 니트로": "discord", "닌텐도 스위치 온라인": "nso",
        // 일본
        "Amazonプライム": "amazon", "楽天プレミアム": "rakuten", "出前館": "demaecan", "U-NEXT": "unext",
        "ABEMAプレミアム": "abema", "DMM TV": "dmmtv", "dアニメストア": "danime", "Leminoプレミアム": "lemino", "FODプレミアム": "fod",
        "TELASA": "telasa", "DAZN": "dazn", "LINE MUSIC": "linemusic", "AWA": "awa", "楽天マガジン": "rakutenmagazine",
        "dマガジン": "dmagazine", "LINEスタンプ プレミアム": "line", "スタディサプリ": "studysapuri",
        // 여러 지역 공통
        "Netflix": "netflix", "YouTube Premium": "youtube", "Hulu": "hulu", "Disney+": "disneyplus", "Apple TV+": "appletv",
        "HBO Max": "hbomax", "Paramount+": "paramount", "Peacock": "peacock", "Amazon Prime": "amazon", "YouTube TV": "youtubetv",
        "Crunchyroll": "crunchyroll", "Spotify": "spotify", "Apple Music": "applemusic", "Amazon Music Unlimited": "amazonmusic",
        "Tidal": "tidal", "SiriusXM": "siriusxm", "Audible": "audible", "Kindle Unlimited": "kindle", "Scribd": "scribd",
        "ChatGPT Plus": "chatgpt", "Claude Pro": "claude", "Gemini Advanced": "gemini", "Copilot Pro": "copilot",
        "Perplexity Pro": "perplexity", "Notion": "notion", "Evernote": "evernote", "Todoist": "todoist", "Canva": "canva",
        "Figma": "figma", "Google One": "googleone", "Dropbox": "dropbox", "1Password": "onepassword", "NordVPN": "nordvpn",
        "ExpressVPN": "expressvpn", "Duolingo": "duolingo", "Babbel": "babbel", "MasterClass": "masterclass",
        "Coursera Plus": "coursera", "Headspace": "headspace", "Calm": "calm", "Strava": "strava", "Peloton": "peloton",
        "Fitbit Premium": "fitbit", "The New York Times": "nyt", "The Washington Post": "wapo", "Medium": "medium",
        "LinkedIn Premium": "linkedin", "X Premium": "x", "Discord Nitro": "discord", "Nintendo Switch Online": "nso",
        "PlayStation Plus": "playstation", "Xbox Game Pass": "xbox", "Uber One": "uber", "DoorDash DashPass": "doordash",
        "Instacart+": "instacart", "Walmart+": "walmart",
    ]

    /// 프리셋 이름과 같으면(대소문자 무시) 그 서비스의 앱 아이콘 에셋 이름
    public static func logo(for name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return logos.first { $0.key.caseInsensitiveCompare(trimmed) == .orderedSame }?.value
    }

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
