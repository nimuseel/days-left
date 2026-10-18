# trial-alarm 개발 계획

체험 종료와 구독 갱신 마감을 놓치지 않게 하는 iOS 앱. 서버·계정 없이 기기 안에서만 동작한다.
App Store 결제와 웹·카드 결제를 모두 다루고, 한국어·영어·일본어로 동시 출시한다.

## 범위

### 등록 경로
| 경로 | 대상 | 해석 |
|---|---|---|
| Apple 설정 › 구독 스크린샷 (공유 시트, 뒷면 탭 단축어) | App Store 결제 | 규칙 기반 `TrialParser` (ko/en/ja) |
| 그 밖의 스크린샷 (웹 결제 확인 화면, 메일, 카드 문자, 앱 안 구독 화면) | 웹·카드 결제 | Foundation Models로 구조화. 미지원 기기는 날짜·금액 후보를 칩으로 보여 주고 사용자가 고름 |
| 텍스트 공유 (메일 본문을 선택해 공유) | 웹·카드 결제 | OCR 없이 위와 같은 해석 |
| 프리셋 빠른 입력 | 자주 쓰는 웹 결제 서비스 | 서비스·주기를 고르고 날짜만 입력 |
| 직접 입력 | 모든 경우 | — |

### 알림
- 마감 = 안전하게 해지할 수 있는 마지막 날
  - App Store: 종료·갱신일 − 2일. Apple은 종료 24시간 전까지 해지하라고 안내하는데 화면에는 가입 시각이 없다. 가입이 0시였다면 종료 전날 0시가 실제 마감이므로 그 전날이 끝까지 안전한 날이다.
  - 웹·카드: 갱신일 − 1일. 정해진 규칙이 없고 대개 갱신일에 결제되지만 결제 시각을 모른다.
- 알림은 모두 오전 9시. 체험: 마감 3일 전, 마감일. 연간 갱신: 마감 14일 전, 3일 전, 마감일.
- 월간 갱신: 기본 끔, 설정 화면이 생기면 켤 수 있게 한다
- 알림 액션: "해지하러 가기"(App Store는 `https://apps.apple.com/account/subscriptions`, 웹은 프리셋의 해지 페이지), "유지할게요"
- 미리 해지하면 체험이 즉시 끝나는지는 서비스마다 다르다. 단정하지 말고 "바로 끝날 수 있어요"로 안내한다.

### 현지화
- UI, 알림 문구, 프리셋 목록, App Store 소개를 ko / en / ja로 만든다.
- 날짜·통화는 `Locale.current`로 해석한다. OCR 첫 언어는 기기 언어로 둔다(Vision은 한중일 언어를 섞어 읽지 못함).
- 프리셋은 지역별로 다르게 둔다. 예: ko는 쿠팡 와우·배민클럽·X 프리미엄, en은 Adobe·Duolingo·Canva, ja는 Amazon 프라임·Adobe.

### 나중으로 미룬 것
Screen Time 사용량 분석, Live Activity, iCloud 동기화, 위젯

## 데이터 모델

```swift
@Model final class Subscription {
    var serviceName: String
    var kind: Kind            // .trial / .renewal
    var cycle: Cycle?         // .monthly / .yearly (갱신일 때)
    var date: Date            // 체험이면 유료 전환일, 갱신이면 갱신일
    var priceText: String?    // OCR 원문 그대로
    var store: Store          // .appStore / .web
    var cancelURL: URL?
    var status: Status        // .active / .cancelled / .kept
}
```

## 일정 (약 8주)

| 단계 | 기간 | 내용 |
|---|---|---|
| 0. 검증 | 3일 | Apple 화면과 웹 결제 화면 스크린샷 수집(`fixtures/README.md`). 공유 확장에서 알림 예약, 딥링크, 단축어 캡처가 되는지, Foundation Models를 쓸 수 있는 조건 확인 |
| 1. 해석기 | 1.5주 | Apple 화면 규칙 해석 + 범용 날짜·금액 후보 추출(ko/en/ja), 테스트 데이터로 단위 테스트 |
| 2. 앱 골격 + 프리셋 ✅ | 1.5주 | SwiftData, 목록, 확인·편집(후보 칩), 프리셋, 직접 입력, 앱 안에서 스크린샷 가져오기 |
| 3. 공유 확장 + 알림 ✅ | 1주 | App Group 저장소로 이전, 이미지·텍스트 공유, 알림 예약·취소·액션. 웹 결제 해지는 우선 검색으로 연결(서비스별 URL은 확인되는 대로 추가) |
| 4. Foundation Models ✅ | 1주 | 범용 스크린샷·텍스트 구조화(원문에 없는 날짜·금액은 버림). 미지원 기기는 후보 칩으로 대체 |
| 5. 단축어 ✅ | 3~4일 | App Intent(확인 화면 없이 등록, 이름을 읽은 항목만·중복 제외), App Shortcuts, 뒷면 탭 안내 |
| 6. 현지화 ✅ + 출시 | 1.5주 | ko/en/ja 번역(String Catalog, Siri 문구 포함) ✅, 실제 기기 QA, 개인정보 라벨, 3개 지역 스토어 소개 |

## 위험
| 위험 | 대응 |
|---|---|
| SubTracker 등이 이미 Apple 화면 OCR을 제공 | 앱을 열지 않는 한 번 등록, 24시간 마감, 웹 결제, 연간 갱신에 집중 |
| 웹 결제 화면은 형식이 제각각 | Foundation Models를 쓰고, 안 되면 후보 칩과 직접 입력으로 대체 |
| 대기 중인 로컬 알림은 최대 64개 | 가까운 마감부터 예약하고, 앱을 열 때 다시 예약 |
| 해지 페이지 URL이 바뀜 | 프리셋 URL을 출시 전에 점검, 깨지면 웹 검색으로 대체 |
| 범위가 커서 일정이 밀림 | 단계 4(Foundation Models)는 후보 칩만으로도 출시할 수 있게 분리 |
