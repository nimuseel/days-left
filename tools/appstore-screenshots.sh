#!/bin/zsh
# App Store 스크린샷 촬영(6.9" iPhone에서 찍어 6.9"·6.3" 둘 다 합성): 언어마다 그 지역 샘플 구독(-seedSamples)으로 화면을 열어 찍는다.
# 먼저 디버그 빌드: xcodebuild -scheme DaysLeft -destination "id=$UDID" -derivedDataPath build/dd build
# 찍은 뒤 문구 합성: python3 tools/compose-screenshots.py
# iPhone Duo: UDID=<듀오> DISPLAY_ID=1 OUT=build/appstore/raw-duo-outer(바깥), DISPLAY_ID=3 OUT=build/appstore/raw-duo-inner(안쪽, DeviceHub에서 펼친 뒤)
set -euo pipefail
cd "$(dirname "$0")/.."

UDID=${UDID:-$(xcrun simctl list devices available | grep -m1 "iPhone 17 Pro Max" | grep -oE '[0-9A-F-]{36}')}
APP=build/dd/Build/Products/Debug-iphonesimulator/DaysLeft.app
BUNDLE=com.nimuseel.daysleft
OUT=${OUT:-build/appstore/raw}
DISPLAY_ID=${DISPLAY_ID:-}
WAIT=${WAIT:-5}  # 듀오는 그리는 데 오래 걸려 15

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
# 상태 막대를 Apple 마케팅 이미지와 같게(9:41, 배터리 가득)
xcrun simctl status_bar "$UDID" override --time 9:41 --dataNetwork wifi --wifiBars 3 --cellularBars 4 \
    --batteryState charged --batteryLevel 100
xcrun simctl install "$UDID" "$APP"

shoot() {
    local lang=$1 locale=$2 name=$3
    shift 3
    xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
    xcrun simctl launch "$UDID" "$BUNDLE" -AppleLanguages "($lang)" -AppleLocale "$locale" -seedSamples "$@" >/dev/null
    sleep $WAIT  # 첫 화면과 아이콘이 다 그려질 때까지
    xcrun simctl io "$UDID" screenshot ${DISPLAY_ID:+--display=$DISPLAY_ID} "$OUT/$lang/$name.png" >/dev/null
    echo "$lang/$name"
}

for lang locale in ko ko_KR en en_US ja ja_JP; do
    mkdir -p "$OUT/$lang"
    shoot $lang $locale 1-timeline -homeMode timeline
    shoot $lang $locale 2-calendar -homeMode calendar
    shoot $lang $locale 3-screenshot -homeMode timeline -tab screenshot
    shoot $lang $locale 4-spending -homeMode timeline -spending
    shoot $lang $locale 5-services -homeMode timeline -tab services
    shoot $lang $locale 6-notifications -homeMode timeline -settings -notificationSettings
done
