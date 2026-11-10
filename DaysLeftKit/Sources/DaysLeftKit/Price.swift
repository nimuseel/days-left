import Foundation

/// 금액 입력·표시. 편집 화면은 통화와 숫자를 따로 받고, 저장할 때 "₩13,900"처럼 통화 서식으로 합친다.
/// 스크린샷·모델에서 읽은 원문("US$20.00", "1,500円")은 parse로 통화와 숫자를 다시 나눈다.
public enum Price {
    /// 고를 수 있는 통화. 기기 지역 통화를 맨 앞에 둔다
    public static func currencies(locale: Locale = .current) -> [String] {
        var codes = ["KRW", "USD", "JPY", "EUR", "GBP"]
        if let local = locale.currency?.identifier {
            codes.removeAll { $0 == local }
            codes.insert(local, at: 0)
        }
        return codes
    }

    public static func defaultCurrency(locale: Locale = .current) -> String {
        locale.currency?.identifier ?? "USD"
    }

    /// 원문에서 통화와 입력 칸에 넣을 숫자(자릿수 구분 포함)를 읽는다. 통화 표시가 없으면 기본 통화로 본다
    public static func parse(_ text: String, locale: Locale = .current) -> (currency: String, input: String) {
        let currency = currency(in: text) ?? defaultCurrency(locale: locale)
        guard let amount = amount(in: text, currency: currency, locale: locale) else { return (currency, "") }
        return (currency, input(for: amount, currency: currency, locale: locale))
    }

    /// 입력 중인 글자를 숫자만 남기고 자릿수 구분을 넣는다. 소수가 있는 통화(USD 등)만 소수점을 받는다
    public static func formatInput(_ text: String, currency: String, locale: Locale = .current) -> String {
        let decimal = locale.decimalSeparator ?? "."
        let fraction = fractionDigits(currency, locale: locale)
        // 숫자 키패드는 지역의 소수점을 쓰지만, 붙여 넣은 값은 "."일 수 있어 둘 다 소수점으로 받는다
        var integer = "", decimals: String?
        for ch in text {
            if ch.isASCII, ch.isNumber {
                if decimals != nil { decimals!.append(ch) } else { integer.append(ch) }
            } else if decimals == nil, String(ch) == decimal || ch == "." {
                // 소수가 없는 통화로 바꾸면 소수점 뒤는 버린다("12.50" USD → 12 KRW, 1250이 되지 않게)
                if fraction == 0 { break }
                decimals = ""
            }
        }
        integer = String(integer.drop { $0 == "0" })
        if integer.isEmpty && decimals != nil { integer = "0" }
        guard !integer.isEmpty, let value = Int(integer.prefix(15)) else { return "" }

        let grouped = value.formatted(.number.grouping(.automatic).locale(locale))
        guard let decimals else { return grouped }
        return grouped + decimal + decimals.prefix(fraction)
    }

    /// 저장·표시용 문구("₩13,900", "US$20.00"). 숫자가 없으면 nil
    public static func text(input: String, currency: String, locale: Locale = .current) -> String? {
        guard let amount = amount(in: input, currency: currency, locale: locale) else { return nil }
        return amount.formatted(.currency(code: currency).locale(locale))
    }

    /// 소수 자리가 있는 통화인지(USD는 있고 KRW·JPY는 없다). 숫자 키패드에 소수점을 둘지 정한다
    public static func hasDecimals(_ currency: String, locale: Locale = .current) -> Bool {
        fractionDigits(currency, locale: locale) > 0
    }

    /// 통화 기호("₩", "$", "¥"). 고르는 메뉴에 코드와 함께 보여 준다.
    /// 지역 서식은 한국에서 USD를 "US$"로 쓰는데 코드와 겹쳐 보여, 아는 통화는 짧은 기호를 쓴다
    public static func symbol(for currency: String, locale: Locale = .current) -> String {
        if let short = ["KRW": "₩", "USD": "$", "JPY": "¥", "EUR": "€", "GBP": "£"][currency] { return short }
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = locale
        formatter.currencyCode = currency
        return formatter.currencySymbol
    }

    /// 입력 칸 금액을 n명이 똑같이 나눈 값(입력 칸 문구). 통화 소수 자리에서 반올림한다
    public static func split(_ input: String, by people: Int, currency: String, locale: Locale = .current) -> String {
        guard let amount = amount(in: input, currency: currency, locale: locale) else { return "" }
        var share = amount / Decimal(people), rounded = Decimal()
        NSDecimalRound(&rounded, &share, fractionDigits(currency, locale: locale), .plain)
        return Self.input(for: rounded, currency: currency, locale: locale)
    }

    /// 금액에서 내 몫을 뺀 나머지(다른 사람에게 돌려받을 돈) 문구. 둘 중 하나라도 없거나 남는 게 없으면 nil
    public static func remainder(_ input: String, minus share: String, currency: String, locale: Locale = .current) -> String? {
        guard let total = amount(in: input, currency: currency, locale: locale),
              let mine = amount(in: share, currency: currency, locale: locale), total > mine else { return nil }
        return (total - mine).formatted(.currency(code: currency).locale(locale))
    }

    /// 구독료를 보는 단위. 오늘 탭의 구독료 카드를 옆으로 밀어 바꾼다
    public enum Period: Int, CaseIterable, Sendable {
        case day, month, year
    }

    /// 구독마다 그 단위의 금액(나눠 내면 내 몫). 해지한 구독과 무료 체험(아직 내지 않는 돈)은 빼고,
    /// 월간·연간을 서로 환산한다(하루는 1년 금액 ÷ 365). missing은 금액을 넣지 않은 구독 수
    public static func amounts(_ subscriptions: [Subscription], per period: Period, locale: Locale = .current)
        -> (items: [(subscription: Subscription, currency: String, amount: Decimal)], missing: Int) {
        var items: [(subscription: Subscription, currency: String, amount: Decimal)] = []
        var missing = 0
        for s in subscriptions where s.kind == .renewal && s.status != .cancelled {
            let currency = s.priceText.flatMap(currency(in:)) ?? defaultCurrency(locale: locale)
            guard let text = s.shareText ?? s.priceText, let amount = amount(in: text, currency: currency, locale: locale) else {
                missing += 1
                continue
            }
            // 연간 구독의 1년 금액이 결제 금액과 딱 맞도록 나누기 전 값에서 바로 구한다
            let yearly = s.cycle == .yearly ? amount : amount * 12
            let value: Decimal = switch period {
            case .day: yearly / 365
            case .month: s.cycle == .yearly ? amount / 12 : amount
            case .year: yearly
            }
            items.append((s, currency, value))
        }
        return (items, missing)
    }

    /// 그 단위의 구독료 합계. 환율 없이 통화별로 따로 합하고 기기 지역 통화를 맨 앞에 둔다
    public static func totals(_ subscriptions: [Subscription], per period: Period, locale: Locale = .current)
        -> (sums: [(currency: String, amount: Decimal)], missing: Int) {
        let (items, missing) = amounts(subscriptions, per: period, locale: locale)
        let sums = Dictionary(grouping: items, by: \.currency).mapValues { $0.reduce(0) { $0 + $1.amount } }
        let local = defaultCurrency(locale: locale)
        let ordered = sums.sorted { ($0.key == local ? "" : $0.key) < ($1.key == local ? "" : $1.key) }
        return (ordered.map { ($0.key, $0.value) }, missing)
    }

    public static func monthlyAmounts(_ subscriptions: [Subscription], locale: Locale = .current)
        -> (items: [(subscription: Subscription, currency: String, amount: Decimal)], missing: Int) {
        amounts(subscriptions, per: .month, locale: locale)
    }

    public static func monthlyTotals(_ subscriptions: [Subscription], locale: Locale = .current)
        -> (sums: [(currency: String, amount: Decimal)], missing: Int) {
        totals(subscriptions, per: .month, locale: locale)
    }

    // MARK: -

    static func fractionDigits(_ currency: String, locale: Locale) -> Int {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = locale
        formatter.currencyCode = currency
        return formatter.maximumFractionDigits
    }

    /// 통화 기호·이름·코드로 통화를 알아낸다. "US$"처럼 긴 것부터 본다
    static func currency(in text: String) -> String? {
        let marks: [(String, String)] = [
            ("US$", "USD"), ("KRW", "KRW"), ("USD", "USD"), ("JPY", "JPY"), ("EUR", "EUR"), ("GBP", "GBP"),
            ("₩", "KRW"), ("￦", "KRW"), ("원", "KRW"), ("¥", "JPY"), ("￥", "JPY"), ("円", "JPY"),
            ("€", "EUR"), ("£", "GBP"), ("$", "USD"),
        ]
        return marks.first { text.contains($0.0) }?.1
    }

    /// 숫자 부분. 소수 자리가 없는 통화(KRW·JPY)는 구분 기호를 모두 자릿수 구분으로 본다
    static func amount(in text: String, currency: String, locale: Locale) -> Decimal? {
        let chars = text.filter { ($0.isASCII && $0.isNumber) || $0 == "." || $0 == "," }
        guard chars.contains(where: \.isNumber) else { return nil }
        var integer = chars, fraction = ""
        // 끝에서 1~2자리 앞의 구분 기호는 소수점이다("1,234.56", "12,50")
        if fractionDigits(currency, locale: locale) > 0, let last = chars.lastIndex(where: { $0 == "." || $0 == "," }),
           (1...2).contains(chars.distance(from: last, to: chars.endIndex) - 1) {
            integer = String(chars[..<last])
            fraction = String(chars[chars.index(after: last)...])
        }
        let digits = integer.filter(\.isNumber)
        return Decimal(string: (digits.isEmpty ? "0" : digits) + (fraction.isEmpty ? "" : "." + fraction))
    }

    static func input(for amount: Decimal, currency: String, locale: Locale) -> String {
        let fraction = fractionDigits(currency, locale: locale)
        let style = Decimal.FormatStyle.number.locale(locale).grouping(.automatic)
            .precision(.fractionLength(0...fraction))
        return amount.formatted(style)
    }
}
