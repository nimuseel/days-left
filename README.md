# 며칠남았지? (Days Left)

체험 종료와 구독 갱신 마감을 놓치지 않게 하는 iOS 앱. 계획은 [docs/PLAN.md](docs/PLAN.md).

## 구조

- `DaysLeftKit/`: 해석기·모델·OCR을 담은 Swift 패키지. Mac에서 바로 테스트한다.
- `App/`: iOS 앱 (SwiftUI, iOS 17+)
- `fixtures/`: 해석기 테스트 자료 ([fixtures/README.md](fixtures/README.md))
- `tools/ocr-dump.swift`: 스크린샷 → OCR JSON
- `tools/make-icon.swift`: 앱 아이콘과 오늘 탭 워드마크용 AppMark 생성(`--mark`), `tools/make-shortcut.py`: 뒷면 탭 단축어 생성

## 개발

```sh
brew install xcodegen
xcodegen generate              # project.yml → DaysLeft.xcodeproj (커밋하지 않음)
open DaysLeft.xcodeproj

cd DaysLeftKit && swift test      # 해석기 테스트
```

디버그 빌드를 `-seedSamples` 인자로 실행하면 샘플 구독이 채워지고, `-editFirst`를 더하면 첫 구독의 편집 화면이, `-tab screenshot|services|manual`을 주면 해당 탭이 열린다(화면 확인·스토어 스크린샷용, 이때 온보딩은 건너뛴다). `-onboarding`은 온보딩을 다시 보여 주고 `-onboardingStep 2|3`으로 단계를 고른다. 오늘 탭 보기는 `-homeMode timeline|calendar|list`로 고른다(UserDefaults 인자).
