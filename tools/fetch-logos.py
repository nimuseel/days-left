"""프리셋 서비스의 실제 앱 아이콘을 App Store 검색 API로 받아 에셋으로 만든다(개발할 때 한 번 실행).

앱은 실행 중에 인터넷에서 로고를 받지 않는다(구독 목록이 외부로 나가지 않게). 받은 아이콘은 그대로 쓰고 변형하지 않는다.
상표는 각 소유자의 것이며 앱은 서비스를 가리키는 용도로만 쓴다(설정 화면에 고지).

사용법(프로젝트 루트):
    python3 tools/fetch-logos.py <내려받을 임시 폴더>
결과: App/Shared/Logos.xcassets/<id>.imageset, tools/logos-report.json(어떤 앱이 골라졌는지 확인용)

검색 결과는 반드시 눈으로 확인한다(제3자 앱이 잡힐 수 있다).
대표 앱이 없는 서비스(Microsoft 365, Adobe CC, iCloud+, Apple One, Apple Arcade, Midjourney 등)는 넣지 않고 분야 아이콘을 쓴다. 이름이 겹치는 앱이 잡힐 수 있어 must(앱 이름에 들어 있어야 하는 말)로 거른다.
"""
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

# id: (국가, 검색어, 앱 이름에 들어 있어야 하는 말)
LOGOS = {
    # 한국
    "coupang": ("kr", "쿠팡", "쿠팡"), "baemin": ("kr", "배달의민족", "배달의민족"), "yogiyo": ("kr", "요기요", "요기요"),
    "naver": ("kr", "네이버", "네이버"), "kurly": ("kr", "컬리", "컬리"),
    "tving": ("kr", "티빙", "TVING"), "wavve": ("kr", "웨이브 wavve", "wavve"), "coupangplay": ("kr", "쿠팡플레이", "쿠팡플레이"),
    "watcha": ("kr", "왓챠", "왓챠"), "laftel": ("kr", "라프텔", "라프텔"),
    "melon": ("kr", "멜론", "멜론"), "genie": ("kr", "지니뮤직", "지니"), "flo": ("kr", "FLO 플로", "FLO"), "bugs": ("kr", "벅스", "벅스"),
    "millie": ("kr", "밀리의 서재", "밀리"), "ridi": ("kr", "리디", "리디"), "welaaa": ("kr", "윌라", "윌라"), "yes24": ("kr", "예스24", "예스24"),
    "kakaotalk": ("kr", "카카오톡", "카카오톡"), "class101": ("kr", "클래스101", "클래스101"),
    "speak": ("kr", "스픽 영어", "스픽"), "malhaevoca": ("kr", "말해보카", "말해보카"), "mybox": ("kr", "네이버 MYBOX", "MYBOX"),
    # 일본
    "rakuten": ("jp", "楽天市場", "楽天市場"), "demaecan": ("jp", "出前館", "出前館"), "unext": ("jp", "U-NEXT", "U-NEXT"),
    "abema": ("jp", "ABEMA", "ABEMA"), "dmmtv": ("jp", "DMM TV", "DMM TV"),
    "danime": ("jp", "dアニメストア", "dアニメストア"), "lemino": ("jp", "Lemino", "Lemino"), "fod": ("jp", "FOD", "FOD"),
    "telasa": ("jp", "TELASA", "TELASA"), "dazn": ("jp", "DAZN", "DAZN"), "linemusic": ("jp", "LINE MUSIC", "LINE MUSIC"),
    "awa": ("jp", "AWA 音楽", "AWA"), "rakutenmagazine": ("jp", "楽天マガジン", "楽天マガジン"), "dmagazine": ("jp", "dマガジン", "dマガジン"),
    "line": ("jp", "LINE", "LINE"), "studysapuri": ("jp", "スタディサプリ", "スタディサプリ"),
    # 글로벌(미국 스토어)
    "netflix": ("us", "Netflix", "Netflix"), "youtube": ("us", "YouTube", "YouTube"), "disneyplus": ("us", "Disney+", "Disney+"),
    "hulu": ("us", "Hulu", "Hulu"), "hbomax": ("us", "HBO Max", "HBO Max"), "paramount": ("us", "Paramount+", "Paramount+"),
    "peacock": ("us", "Peacock TV", "Peacock"), "appletv": ("us", "Apple TV", "Apple TV"), "youtubetv": ("us", "YouTube TV", "YouTube TV"),
    "crunchyroll": ("us", "Crunchyroll", "Crunchyroll"), "amazon": ("us", "Amazon Shopping", "Amazon"),
    "spotify": ("us", "Spotify", "Spotify"), "applemusic": ("us", "Apple Music", "Apple Music"),
    "amazonmusic": ("us", "Amazon Music", "Amazon Music"), "tidal": ("us", "TIDAL Music", "TIDAL"), "siriusxm": ("us", "SiriusXM", "SiriusXM"),
    "audible": ("us", "Audible", "Audible"), "kindle": ("us", "Amazon Kindle", "Kindle"), "scribd": ("us", "Scribd", "Scribd"),
    "chatgpt": ("us", "ChatGPT", "ChatGPT"), "claude": ("us", "Claude by Anthropic", "Claude"), "gemini": ("us", "Google Gemini", "Gemini"),
    "copilot": ("us", "Microsoft Copilot", "Copilot"), "perplexity": ("us", "Perplexity", "Perplexity"),
    "notion": ("us", "Notion", "Notion"), "evernote": ("us", "Evernote", "Evernote"),
    "todoist": ("us", "Todoist", "Todoist"), "canva": ("us", "Canva", "Canva"),
    "figma": ("us", "Figma", "Figma"), "googleone": ("us", "Google One", "Google One"), "dropbox": ("us", "Dropbox", "Dropbox"),
    "onepassword": ("us", "1Password", "1Password"), "nordvpn": ("us", "NordVPN", "NordVPN"), "expressvpn": ("us", "ExpressVPN", "ExpressVPN"),
    "duolingo": ("us", "Duolingo", "Duolingo"), "babbel": ("us", "Babbel", "Babbel"), "masterclass": ("us", "MasterClass", "MasterClass"),
    "coursera": ("us", "Coursera", "Coursera"), "headspace": ("us", "Headspace", "Headspace"), "calm": ("us", "Calm", "Calm"),
    "strava": ("us", "Strava", "Strava"), "peloton": ("us", "Peloton", "Peloton"), "fitbit": ("us", "Fitbit", "Fitbit"),
    "nyt": ("us", "NYTimes", "NYTimes"), "wapo": ("us", "Washington Post", "Washington Post"),
    "medium": ("us", "Medium", "Medium"), "linkedin": ("us", "LinkedIn", "LinkedIn"), "x": ("us", "X Twitter", "X"),
    "discord": ("us", "Discord", "Discord"), "nso": ("us", "Nintendo Switch Online", "Nintendo Switch App"),
    "playstation": ("us", "PlayStation App", "PlayStation"), "xbox": ("us", "Xbox", "XBOX"),
    "uber": ("us", "Uber", "Uber"), "doordash": ("us", "DoorDash", "DoorDash"), "instacart": ("us", "Instacart", "Instacart"),
    "walmart": ("us", "Walmart", "Walmart"),
}

OUT = "App/Shared/Logos.xcassets"


def search(country: str, term: str) -> list[dict]:
    url = "https://itunes.apple.com/search?" + urllib.parse.urlencode(
        {"term": term, "country": country, "entity": "software", "limit": 10})
    for attempt in range(5):
        time.sleep(3)  # 검색 API는 분당 20회 정도로 제한된다
        try:
            with urllib.request.urlopen(url, timeout=20) as r:
                return json.load(r)["results"]
        except urllib.error.HTTPError as e:
            if e.code != 429:
                raise
            time.sleep(30 * (attempt + 1))
    raise RuntimeError(f"rate limited: {term}")


def install(logo_id: str, raw: str) -> None:
    """512px JPEG 원본을 그대로 넣는다(다시 압축하거나 줄이지 않음). 3x로 두면 170pt까지 선명해서
    아이콘 고르기 미리보기(72pt)와 큰 글자 크기(@ScaledMetric)에서도 흐려지지 않는다"""
    if subprocess.run(["sips", "-g", "pixelWidth", raw], capture_output=True, text=True).stdout.split()[-1] != "512":
        raise RuntimeError(f"{logo_id}: 512px가 아니다")
    folder = f"{OUT}/{logo_id}.imageset"
    shutil.rmtree(folder, ignore_errors=True)
    os.makedirs(folder)
    shutil.copy(raw, f"{folder}/{logo_id}.jpg")
    with open(f"{folder}/Contents.json", "w") as f:
        json.dump({"images": [{"filename": f"{logo_id}.jpg", "idiom": "universal", "scale": "3x"}],
                   "info": {"author": "xcode", "version": 1}}, f, indent=2)


def main(tmp: str) -> None:
    os.makedirs(OUT, exist_ok=True)
    with open(f"{OUT}/Contents.json", "w") as f:
        json.dump({"info": {"author": "xcode", "version": 1}}, f, indent=2)
    report_path = "tools/logos-report.json"
    report = json.load(open(report_path)) if os.path.exists(report_path) else {}
    for logo_id, (country, term, must) in LOGOS.items():
        if os.path.exists(f"{OUT}/{logo_id}.imageset") and "app" in report.get(logo_id, {}):
            continue  # 이미 받았다. 다시 받으려면 그 imageset을 지운다
        results = search(country, term)
        pick = next((r for r in results if must.lower() in r["trackName"].lower()), None)
        if pick is None:
            report[logo_id] = {"error": "no match", "candidates": [r["trackName"] for r in results[:5]]}
            print(f"MISS {logo_id}: {[r['trackName'] for r in results[:3]]}")
            continue
        raw = os.path.join(tmp, f"{logo_id}.img")
        urllib.request.urlretrieve(pick["artworkUrl512"], raw)
        install(logo_id, raw)
        report[logo_id] = {"app": pick["trackName"], "seller": pick.get("sellerName"), "bundleId": pick.get("bundleId")}
        print(f"ok   {logo_id}: {pick['trackName']} — {pick.get('sellerName')}", flush=True)
        with open(report_path, "w") as f:  # 중간에 끊겨도 받은 것까지 남긴다
            json.dump(report, f, ensure_ascii=False, indent=2)


if __name__ == "__main__":
    main(sys.argv[1])
