# Trial Alarm

체험 종료와 구독 갱신 마감을 놓치지 않게 하는 iOS 앱. 계획은 [docs/PLAN.md](docs/PLAN.md).

## 구조

- `TrialKit/`: 해석기·모델·OCR을 담은 Swift 패키지. Mac에서 바로 테스트한다.
- `App/`: iOS 앱 (SwiftUI, iOS 17+)
- `fixtures/`: 해석기 테스트 자료 ([fixtures/README.md](fixtures/README.md))
- `tools/ocr-dump.swift`: 스크린샷 → OCR JSON

## 개발

```sh
brew install xcodegen
xcodegen generate              # project.yml → TrialAlarm.xcodeproj (커밋하지 않음)
open TrialAlarm.xcodeproj

cd TrialKit && swift test      # 해석기 테스트
```
