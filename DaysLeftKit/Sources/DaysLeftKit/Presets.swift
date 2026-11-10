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

extension ServiceCategory {
    /// 지출 분석 차트의 묶음. 어두운 화면에서 구분되는 색이 6개뿐이라 17개 분야를 6개로 묶는다
    public var group: SpendingGroup {
        switch self {
        case .video, .music, .gaming: .entertainment
        case .ai, .productivity, .design, .cloud: .work
        case .shopping, .delivery, .membership: .living
        case .education, .reading, .news: .learning
        case .fitness, .wellness: .health
        case .social, .security: .other
        }
    }
}

/// 지출 분석 묶음. 순서가 차트 색 순서(Theme.chart)다
public enum SpendingGroup: Int, CaseIterable, Comparable, Sendable {
    case entertainment, work, living, learning, health, other

    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    /// 묶음마다 고른 차트 색 번호. 저장 값("012345")이 비었거나 깨졌으면 기본(묶음 순서 그대로)
    public static func colorOrder(_ stored: String) -> [Int] {
        let order = stored.compactMap(\.wholeNumberValue)
        return order.sorted() == Array(allCases.indices) ? order : Array(allCases.indices)
    }

    /// 이 묶음에 color를 주고, 그 색을 쓰던 묶음과 맞바꾼다(두 묶음이 같은 색이 되지 않게)
    public func choosing(_ color: Int, stored: String) -> String {
        var order = Self.colorOrder(stored)
        if let other = order.firstIndex(of: color) { order.swapAt(other, rawValue) }
        return order.map(String.init).joined()
    }
}

/// 직접 입력할 때 고르는 서비스 목록(지역별)과 서비스 이름 → 분야·아이콘·해지 페이지.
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

    /// 프리셋 이름 → 웹 결제를 해지하는 곳. 서비스 공식 계정 페이지, 없으면 공식 해지 도움말.
    /// Apple·Google·Microsoft 서비스는 각 회사의 구독 관리 페이지로 보낸다.
    /// ponytail: 공식 자료로 확인한 서비스만 넣었다(2026-11). 앱에서만 해지하는 서비스(쿠팡·밀리의 서재 등)는 검색으로 남긴다
    static let cancelPages: [String: String] = {
        let apple = "https://apps.apple.com/account/subscriptions"
        let google = "https://play.google.com/store/account/subscriptions"
        let microsoft = "https://account.microsoft.com/services"
        let adobe = "https://account.adobe.com/plans"
        let netflix = "https://www.netflix.com/cancelplan"
        let youtube = "https://www.youtube.com/paid_memberships"
        let disney = "https://help.disneyplus.com/article/disneyplus-cancel"
        let spotify = "https://support.spotify.com/article/cancel-premium/"
        let canva = "https://www.canva.com/help/cancel-canva-plan/"
        let notion = "https://www.notion.com/help/upgrade-or-downgrade-your-plan"
        let dropbox = "https://help.dropbox.com/plans/downgrade-dropbox-individual-plans"
        let linkedin = "https://www.linkedin.com/help/billing/answer/a545578"
        let discord = "https://support.discord.com/hc/articles/19580873036695"
        let nintendo = "https://accounts.nintendo.com/"
        return [
            "애플 TV": apple, "애플 뮤직": apple, "Apple TV": apple, "Apple Music": apple, "Apple Arcade": apple,
            "Apple One": apple, "iCloud": apple,
            "구글 원": google, "Google One": google, "Gemini": google,
            "Microsoft 365": microsoft, "Xbox Game Pass": microsoft, "Copilot": microsoft,
            "어도비": adobe, "Adobe": adobe, "Adobe Creative Cloud": adobe,
            "넷플릭스": netflix, "Netflix": netflix, "유튜브": youtube, "YouTube": youtube,
            "디즈니+": disney, "Disney+": disney, "스포티파이": spotify, "Spotify": spotify,
            "ChatGPT": "https://help.openai.com/en/articles/7232927",
            "Claude": "https://support.claude.com/en/articles/8325617-how-do-i-cancel-my-paid-claude-subscription",
            "캔바": canva, "Canva": canva, "노션": notion, "Notion": notion, "드롭박스": dropbox, "Dropbox": dropbox,
            "링크드인": linkedin, "LinkedIn": linkedin, "디스코드": discord, "Discord": discord,
            "닌텐도 스위치 온라인": nintendo, "Nintendo Switch Online": nintendo,
            "PlayStation Plus": "https://www.playstation.com/support/store/cancel-ps-store-subscription/",
            "X": "https://help.x.com/en/forms/x-premium",
            "Perplexity": "https://www.perplexity.ai/help-center/en/articles/10354283-canceling-a-subscription",
            "NordVPN": "https://support.nordvpn.com/hc/en-us/articles/19556844985489",
            // 영어권
            "HBO Max": "https://www.hbomax.com/subscription",
            "Peacock": "https://www.peacocktv.com/help/article/cancellation",
            "Headspace": "https://www.headspace.com/subscription/manage",
            "Calm": "https://support.calm.com/hc/en-us/articles/115002473607",
            "DoorDash": "https://help.doordash.com/en-us/consumers/article/how-do-i-cancel-my-dashpass-subscription",
            "YouTube TV": "https://support.google.com/youtubetv/answer/7129668",
            "Tidal": "https://support.tidal.com/hc/en-us/articles/201314601",
            "SiriusXM": "https://www.siriusxm.com/help/manage-or-cancel-service",
            "Figma": "https://help.figma.com/hc/en-us/articles/360046216313",
            "Evernote": "https://help.evernote.com/hc/articles/115005949208",
            "Todoist": "https://www.todoist.com/help/articles/cancel-a-todoist-subscription-08AmJLVkC",
            "Midjourney": "https://docs.midjourney.com/hc/en-us/articles/25384024738573",
            "ExpressVPN": "https://www.expressvpn.com/support/manage-account/cancel-expressvpn-subscription/",
            "MasterClass": "https://www.masterclass.com/help-center/masterclass/answers/canceling-your-subscription-renewal--id--M2McWBvNTh-WNRR6llmkAw",
            "Babbel": "https://support.babbel.com/hc/articles/205600298",
            "Medium": "https://help.medium.com/hc/en-us/articles/360006277374",
            "The Washington Post": "https://helpcenter.washingtonpost.com/hc/en-us/articles/360000177571",
            // 일본
            "LINE MUSIC": "https://help2.line.me/LINEMusic/?contentId=20024435",
        ]
    }()

    /// 웹 해지 주소가 없는 서비스의 해지 위치. 메뉴 이름이 그 서비스의 언어라 번역하지 않는다.
    /// ponytail: 여러 해설 자료에서 일치한 큰 메뉴까지만 적었다(2026-11, 공식 도움말 없음). 서비스가 메뉴를 바꾸면 고친다
    static let cancelHints: [String: String] = [
        "쿠팡": "쿠팡 앱 › 마이쿠팡 › 와우 멤버십 관리에서 해지해요.",
        "쿠팡플레이": "쿠팡플레이만 따로 해지할 수 없어요. 쿠팡 앱 › 마이쿠팡 › 와우 멤버십 관리에서 해지해요.",
        "배달의민족": "배달의민족 앱 › 마이배민 › 배민클럽 아래 '해지하기'에서 해지해요.",
        "네이버": "네이버 앱 › 네이버플러스 멤버십 관리에서 해지해요.",
        "티빙": "티빙 앱·웹 › MY › 이용권에서 정기결제를 해지해요.",
        "멜론": "멜론 앱·웹 › 이용권 관리 › 결제방법 변경/해지에서 해지해요.",
        "밀리의 서재": "밀리의 서재 앱·웹 › 관리 › 나의 정기구독에서 해지해요.",
        "왓챠": "왓챠 앱 › 마이페이지 › 설정 › 계정 설정 › 해지하기에서 해지해요.",
        "요기요": "요기요 앱 › 마이요기요 › 요기패스X 구독관리에서 해지해요.",
        "T 우주": "T 월드 앱 › T 우주 › 나의 구독 › 이용 상품에서 해지 신청해요.",
        "U-NEXT": "U-NEXTのWebサイト › アカウント・契約 › 契約内容の確認・解約から解約します（アプリからは解約できません）。",
        "ABEMA": "ABEMAのWebサイト › メニュー › 視聴プランから解約します。",
        "DMM TV": "DMMのWebサイト › DMMプレミアムの利用状況 › プランを解約するから解約します。",
        "dアニメストア": "My docomoまたはdアニメストアのWebサイトから解約します。",
        "Lemino": "ドコモ回線ならMy docomo、それ以外はLeminoのWebサイトから解約します（アプリからは解約できません）。",
        "FOD": "FODのWebサイト › マイページから解約します（アプリからは解約できません）。",
        "TELASA": "au IDの「各種サービス入会・退会」ページからTELASAを退会します。",
        "楽天マガジン": "楽天マガジンのWebサイト › ご契約内容の確認・変更 › 解約ページへから解約します（アプリからは解約できません）。",
        "dマガジン": "dマガジンのWebサイトにdアカウントでログインして解約します。",
    ]

    /// 웹 해지 주소가 없을 때 보여 줄 해지 위치 안내(없으면 nil)
    public static func cancelHint(for name: String) -> String? {
        presetName(for: name).flatMap { cancelHints[$0] }
    }

    /// 나라마다 도메인·운영사가 다른 서비스: 프리셋 이름 → 지역 → 주소. 표에 없는 지역은 검색으로 보낸다
    static let regionalCancelPages: [String: [String: String]] = {
        // 한국에서는 보통 미국 아마존을 쓴다
        let amazon = ["US": "amazon.com", "KR": "amazon.com", "JP": "amazon.co.jp", "GB": "amazon.co.uk", "DE": "amazon.de",
                      "FR": "amazon.fr", "IT": "amazon.it", "ES": "amazon.es", "CA": "amazon.ca", "AU": "amazon.com.au",
                      "IN": "amazon.in", "MX": "amazon.com.mx", "BR": "amazon.com.br"]
        let prime = amazon.mapValues { "https://www.\($0)/gp/primecentral" }
        let audible = ["US": "audible.com", "GB": "audible.co.uk", "CA": "audible.ca", "AU": "audible.com.au", "IN": "audible.in"]
            .mapValues { "https://www.\($0)/help/article/cancel-membership" }
        let amazonHelp = { (domain: String, node: String) in "https://www.\(domain)/gp/help/customer/display.html?nodeId=\(node)" }
        return [
            "Amazon Prime": prime, "Amazonプライム": prime, "Audible": audible,
            // 공식 도움말을 확인한 나라만(일본은 검색)
            "Kindle Unlimited": ["US": amazonHelp("amazon.com", "GLSQ4722655M4ZEJ")],
            "Amazon Music": ["US": amazonHelp("amazon.com", "GCRZL3F2UZMNP3T3"), "GB": amazonHelp("amazon.co.uk", "GCRZL3F2UZMNP3T3")],
            // 일본 Hulu는 미국과 다른 회사다
            "Hulu": ["JP": "https://help.hulu.jp/hc/ja/articles/360044687373"],
            "DAZN": ["JP": "https://www.dazn.com/ja-JP/help/articles/cancel-sub-general-jp"],
        ]
    }()

    /// 웹 결제 해지 페이지(프리셋이 아니거나 그 지역에서 확인된 페이지가 없으면 nil)
    public static func cancelPage(for name: String, region: String? = Locale.current.region?.identifier) -> URL? {
        guard let preset = presetName(for: name) else { return nil }
        let page = cancelPages[preset] ?? region.flatMap { regionalCancelPages[preset]?[$0] }
        return page.flatMap(URL.init(string:))
    }

    /// 그 서비스의 앱 아이콘 에셋 이름(프리셋이 아니거나 대표 앱이 없으면 nil)
    public static func logo(for name: String) -> String? {
        presetName(for: name).flatMap { logos[$0] }
    }

    /// 프리셋은 서비스 이름만 둔다. 입력·스크린샷에서 온 이름은 대소문자·띄어쓰기·전각을 무시하고, 다른 언어 표기(별칭)도 찾는다.
    /// 그래도 없으면 "ChatGPT Plus", "ABEMAプレミアム"처럼 끝에 붙은 플랜 단어를 떼어 가며 찾는다
    public static func presetName(for name: String) -> String? {
        var candidate = key(name)
        while !candidate.isEmpty {
            if let hit = index[candidate] { return hit }
            guard let word = planWords.first(where: { candidate.hasSuffix($0) }) else { return nil }
            candidate = String(candidate.dropLast(word.count))
        }
        return nil
    }

    /// 서비스 탭 검색: 프리셋 이름이나 그 별칭에 검색어가 들어 있으면 보여 준다("클로드" → Claude)
    public static func matches(_ preset: String, query: String) -> Bool {
        let q = key(query)
        return q.isEmpty || ([preset] + aliases.filter { $0.value == preset }.map(\.key)).contains { key($0).contains(q) }
    }

    /// 비교용 키: 대소문자·전각/반각·악센트 무시, 공백·가운뎃점 제거
    static func key(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .widthInsensitive, .diacriticInsensitive], locale: nil)
            .filter { !$0.isWhitespace && $0 != "·" && $0 != "・" }
    }

    static let allNames = (korea + japan + global).map(\.name)
    static let planWords = ["plus", "pro", "max", "premium", "advanced", "ultra", "nitro", "unlimited", "lite", "membership", "+",
                            "플러스", "프로", "프리미엄", "멤버십", "プレミアム", "プラス", "プロ", "メンバーシップ"].map(key)

    /// 키 → 프리셋 이름(프리셋 이름과 별칭). 같은 키가 다른 프리셋을 가리키면 먼저 넣은 것이 이긴다(테스트로 막는다)
    static let index: [String: String] = {
        var map: [String: String] = [:]
        for name in allNames { map[key(name)] = map[key(name)] ?? name }
        for (alias, name) in aliases { map[key(alias)] = map[key(alias)] ?? name }
        return map
    }()

    /// 다른 언어 표기와 흔히 쓰는 이름 → 프리셋 이름. 다른 지역 프리셋에 이미 있는 표기(넷플릭스 ↔ Netflix)는 넣지 않는다
    static let aliases: [String: String] = [
        // AI
        "챗GPT": "ChatGPT", "챗지피티": "ChatGPT", "チャットGPT": "ChatGPT", "OpenAI": "ChatGPT",
        "클로드": "Claude", "クロード": "Claude", "Anthropic": "Claude",
        "제미나이": "Gemini", "제미니": "Gemini", "ジェミニ": "Gemini", "ジェミナイ": "Gemini",
        "코파일럿": "Copilot", "コパイロット": "Copilot", "퍼플렉시티": "Perplexity", "パープレキシティ": "Perplexity",
        "미드저니": "Midjourney", "ミッドジャーニー": "Midjourney",
        // 영상
        "ネットフリックス": "Netflix", "ユーチューブ": "YouTube",
        "디즈니플러스": "Disney+", "ディズニープラス": "Disney+", "훌루": "Hulu", "フールー": "Hulu",
        "에이치비오 맥스": "HBO Max", "HBO 맥스": "HBO Max", "파라마운트+": "Paramount+", "파라마운트 플러스": "Paramount+",
        "パラマウントプラス": "Paramount+", "피콕": "Peacock", "애플티비": "애플 TV", "アップルTV": "Apple TV",
        "아마존 프라임": "Amazon Prime", "아마존": "Amazon Prime", "Amazon": "Amazon Prime", "Prime Video": "Amazon Prime",
        "프라임 비디오": "Amazon Prime", "プライムビデオ": "Amazonプライム", "アマゾンプライム": "Amazonプライム",
        "유튜브 TV": "YouTube TV", "크런치롤": "Crunchyroll", "クランチロール": "Crunchyroll",
        "TVING": "티빙", "Wavve": "웨이브", "Coupang Play": "쿠팡플레이", "Watcha": "왓챠", "Laftel": "라프텔",
        "유넥스트": "U-NEXT", "ユーネクスト": "U-NEXT", "아베마": "ABEMA", "アベマ": "ABEMA", "다존": "DAZN", "ダゾーン": "DAZN",
        "レミノ": "Lemino", "テラサ": "TELASA", "d anime store": "dアニメストア",
        // 음악
        "Melon": "멜론", "Genie": "지니뮤직", "Genie Music": "지니뮤직", "지니": "지니뮤직", "FLO": "플로", "Bugs": "벅스",
        "スポティファイ": "Spotify", "アップルミュージック": "Apple Music", "아마존 뮤직": "Amazon Music",
        "アマゾンミュージック": "Amazon Music", "타이달": "Tidal", "라인뮤직": "LINE MUSIC", "ラインミュージック": "LINE MUSIC",
        // 독서
        "Millie": "밀리의 서재", "밀리": "밀리의 서재", "RIDI": "리디", "리디북스": "리디", "리디셀렉트": "리디", "Welaaa": "윌라",
        "YES24": "예스24", "예스24 북클럽": "예스24", "오디블": "Audible", "オーディブル": "Audible",
        "킨들 언리미티드": "Kindle Unlimited", "킨들": "Kindle Unlimited", "Kindle": "Kindle Unlimited",
        "キンドルアンリミテッド": "Kindle Unlimited", "キンドル": "Kindle Unlimited",
        // 쇼핑·배달(예전 멤버십 이름 포함)
        "Coupang": "쿠팡", "クーパン": "쿠팡", "쿠팡 와우": "쿠팡", "로켓와우": "쿠팡", "와우 멤버십": "쿠팡",
        "배민": "배달의민족", "Baemin": "배달의민족", "배민클럽": "배달의민족", "Yogiyo": "요기요", "요기패스": "요기요", "요기패스X": "요기요",
        "Naver": "네이버", "ネイバー": "네이버", "네이버플러스": "네이버", "Kurly": "컬리", "마켓컬리": "컬리", "컬리멤버스": "컬리",
        "라쿠텐": "楽天市場", "Rakuten": "楽天市場", "楽天": "楽天市場", "楽天プレミアム": "楽天市場", "Demaecan": "出前館",
        "우버": "Uber", "ウーバー": "Uber", "Uber One": "Uber", "Uber Eats": "Uber", "우버이츠": "Uber", "ウーバーイーツ": "Uber",
        "도어대시": "DoorDash", "DashPass": "DoorDash", "인스타카트": "Instacart", "월마트": "Walmart",
        "우주패스": "T 우주",
        // 소셜
        "KakaoTalk": "카카오톡", "Kakao": "카카오톡", "카톡": "카카오톡", "카카오 이모티콘": "카카오톡", "이모티콘 플러스": "카카오톡",
        "라인": "LINE", "ライン": "LINE", "LINEスタンプ": "LINE", "트위터": "X", "Twitter": "X", "ツイッター": "X", "엑스": "X",
        "リンクトイン": "LinkedIn", "ディスコード": "Discord",
        // 생산성·디자인·클라우드·보안
        "ノーション": "Notion", "마이크로소프트 365": "Microsoft 365", "MS 365": "Microsoft 365", "Office 365": "Microsoft 365",
        "오피스 365": "Microsoft 365", "에버노트": "Evernote", "エバーノート": "Evernote", "투두이스트": "Todoist",
        "어도비 크리에이티브 클라우드": "Adobe Creative Cloud", "Creative Cloud": "Adobe Creative Cloud", "アドビ": "Adobe",
        "キャンバ": "Canva", "피그마": "Figma", "フィグマ": "Figma", "グーグルワン": "Google One",
        "아이클라우드": "iCloud", "iCloud+": "iCloud", "ドロップボックス": "Dropbox", "마이박스": "네이버 MYBOX", "MYBOX": "네이버 MYBOX",
        "원패스워드": "1Password", "노드VPN": "NordVPN", "익스프레스VPN": "ExpressVPN",
        // 교육·건강·뉴스
        "デュオリンゴ": "Duolingo", "Speak": "스픽", "Class101": "클래스101", "바벨": "Babbel", "마스터클래스": "MasterClass",
        "코세라": "Coursera", "헤드스페이스": "Headspace", "캄": "Calm", "스트라바": "Strava", "ストラバ": "Strava",
        "펠로톤": "Peloton", "핏빗": "Fitbit", "フィットビット": "Fitbit",
        "뉴욕타임스": "The New York Times", "NYT": "The New York Times", "New York Times": "The New York Times",
        "ニューヨーク・タイムズ": "The New York Times", "워싱턴포스트": "The Washington Post", "Washington Post": "The Washington Post",
        "미디엄": "Medium",
        // 게임·애플
        "ニンテンドースイッチオンライン": "Nintendo Switch Online", "닌텐도 온라인": "닌텐도 스위치 온라인",
        "플레이스테이션 플러스": "PlayStation Plus", "플스 플러스": "PlayStation Plus", "PS Plus": "PlayStation Plus",
        "プレイステーションプラス": "PlayStation Plus", "엑스박스 게임패스": "Xbox Game Pass", "게임패스": "Xbox Game Pass",
        "Game Pass": "Xbox Game Pass", "ゲームパス": "Xbox Game Pass",
        "애플 아케이드": "Apple Arcade", "アップルアーケード": "Apple Arcade", "애플 원": "Apple One", "アップルワン": "Apple One",
    ]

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
