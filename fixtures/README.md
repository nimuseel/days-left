# 테스트 자료 (Phase 0)

Apple 설정 › 구독 화면의 스크린샷을 OCR 결과 JSON으로 바꿔 `TrialParser` 테스트에 쓴다.

- `screenshots/`: 원본 스크린샷. 개인정보가 있어 커밋하지 않는다(.gitignore).
- `ocr/`: `tools/ocr-dump.swift` 결과. 이메일은 `user@example.com`으로 가려진다. 이 폴더만 커밋한다.

## 파일 이름

`{로케일}_{화면}_{상태}_{번호}.png` (예: `ko-KR_detail_trial_1.png`)

OCR 도구가 앞의 로케일을 첫 번째 인식 언어로 쓰므로 반드시 붙인다.
Vision은 한·중·일 글자를 첫 언어 기준으로만 읽기 때문이다.

## 캡처 목록

경로: 설정 › [내 이름] › 구독. 기기 언어와 지역은 설정 › 일반 › 언어 및 지역에서 함께 바꾼다.

| 화면_상태 | 설명 | ko-KR | en-US | en-GB | ja-JP |
|---|---|---|---|---|---|
| `list_mixed` | 구독 목록(활성·만료 섹션이 같이 보이게) | ☐ | ☐ | ☐ | ☐ |
| `detail_trial` | 무료 체험 중인 구독 상세 | ☐ | ☐ | ☐ | ☐ |
| `detail_active` | 유료 구독 중(자동 갱신) | ☐ | ☐ | ☐ | ☐ |
| `detail_cancelled` | 해지했지만 기간이 남은 구독 | ☐ | ☐ | ☐ | ☐ |
| `detail_expired` | 만료된 구독 | ☐ | ☐ | ☐ | ☐ |
| `confirm_trial` | 체험 시작 직후 확인 시트(가능하면) | ☐ | ☐ | ☐ | ☐ |

### 웹·카드 결제 (범용 해석기용)

있는 것만 찍는다. 화면 이름은 `web`, 상태는 서비스명으로 쓴다(예: `ko-KR_web_coupang_1.png`).

| 화면 | 예시 |
|---|---|
| 웹 결제·체험 시작 확인 페이지 | Adobe, Duolingo, Canva, X 프리미엄 |
| 결제·갱신 안내 메일 | 서비스 영수증, 체험 종료 예고 메일 |
| 카드 결제 문자·카드사 앱 알림 | 정기결제 승인 |
| 서비스 앱 안의 구독 관리 화면 | 쿠팡 와우, 배민클럽, Amazon 프라임 |

메일과 문자는 텍스트로도 테스트하므로, 본문을 복사해 `fixtures/text/{로케일}_{종류}_{서비스}.txt`로 함께 저장한다. 개인정보는 지운다.

### 참고

- en-GB는 날짜 순서(17 Nov)가 달라 파서 검증에 필요하다.
- ko-KR은 `detail_trial` 하나를 다크 모드로 한 장 더 찍는다(`ko-KR_detail_trial_dark_1.png`).
- 체험 상태가 없으면 App Store에서 무료 체험이 있는 앱을 하나 시작해 `detail_trial`을 찍는다.
  **해지는 반드시 캡처한 뒤에** 한다. 체험 중 해지하면 체험이 바로 끝날 수 있다. 해지 후 화면은 `detail_cancelled`로 찍는다.
- 금액 통화는 언어가 아니라 Apple 계정 국가를 따르므로 바뀌지 않아도 된다.

## 웹에서 모은 참고 자료 (`_ref-iosNN`)

이름에 `_ref-iosNN`이 붙은 파일은 사용법 기사에서 가져와 휴대폰 한 대 단위로 자른 옛 iOS 화면이다.
외부 저작물이므로 원본은 커밋하지 않는다. 문구 레퍼런스로만 쓰고, 현재 iOS 화면은 직접 캡처해 채운다.

| 파일 | 출처 |
|---|---|
| `ko-KR_*_ref-ios15-dark` | [익스트림 매뉴얼 (2022)](https://extrememanual.net/41821) |
| `ja-JP_*_ref-ios13` | [iPhone Mania (2019)](https://iphone-mania.jp/news-264042/) |
| `en-US_list_mixed_ref-ios12` | [MacTrast (2019)](https://www.mactrast.com/2019/02/how-to-cancel-or-change-subscriptions-on-your-ios-device/) |

정답은 `expected.json`에 있다. 화면을 보고 직접 적었다.

## 변환

AirDrop 등으로 `screenshots/`에 넣고 프로젝트 루트에서 실행한다.

```sh
swift tools/ocr-dump.swift fixtures/screenshots fixtures/ocr
```
