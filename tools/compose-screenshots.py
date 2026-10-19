#!/usr/bin/env python3
"""App Store 스크린샷 합성: 찍은 화면(build/appstore/raw/<언어>) 위에 문구를 얹어 6.9"(1320×2868) 이미지로 만든다.
결과: build/appstore/<언어>/<번호>.png — App Store Connect에 그대로 올린다.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "build/appstore/raw"
OUT = ROOT / "build/appstore"
W, H = 1320, 2868

# 앱 아이콘의 세이지(Theme.prominent)를 바탕으로, 어두운 앱 화면이 또렷하게 떠 보이게 한다
TOP, BOTTOM = (0x3A, 0x62, 0x47), (0x1E, 0x33, 0x25)

FONTS = {
    "ko": ("/System/Library/Fonts/AppleSDGothicNeo.ttc", 6),  # Bold
    "en": ("/System/Library/Fonts/SFNSRounded.ttf", 0),
    "ja": ("/System/Library/Fonts/ヒラギノ角ゴシック W7.ttc", 0),
}

# 화면마다 한 가지만 말한다(제목은 두 줄 이내)
CAPTIONS = {
    "ko": {
        "1-timeline": ("결제되기 전에\n미리 알려 드려요", "무료 체험·자동 갱신 해지 마감 알림"),
        "2-calendar": ("이번 달 마감을\n한눈에", "날짜를 누르면 그날 마감이 보여요"),
        "3-screenshot": ("스크린샷 한 장으로\n바로 등록", "날짜와 금액은 앱이 읽어요"),
        "4-services": ("자주 쓰는 서비스는\n골라서 바로", "넷플릭스, 쿠팡, 티빙 등"),
        "5-list": ("모든 구독을\n한곳에서", "서버 없이 기기 안에서만 처리해요"),
    },
    "en": {
        "1-timeline": ("Get reminded\nbefore you’re charged", "Free trial and renewal deadlines"),
        "2-calendar": ("See this month’s\ndeadlines at a glance", "Tap a day to see what’s due"),
        "3-screenshot": ("Add one with\na single screenshot", "Dates and prices are read for you"),
        "4-services": ("Pick a popular\nservice and go", "Netflix, Spotify, ChatGPT and more"),
        "5-list": ("All your subscriptions\nin one place", "Everything stays on your device"),
    },
    "ja": {
        "1-timeline": ("請求される前に\nお知らせ", "無料体験・自動更新の解約期限を通知"),
        "2-calendar": ("今月の期限が\nひと目でわかる", "日付をタップするとその日の期限を表示"),
        "3-screenshot": ("スクショ1枚で\nすぐ登録", "日付と金額はアプリが読み取ります"),
        "4-services": ("よく使うサービスは\n選ぶだけ", "U-NEXT、Netflix、Amazonプライムなど"),
        "5-list": ("すべてのサブスクを\nひとつの場所に", "データは端末内だけで処理します"),
    },
}


def font(lang: str, size: int) -> ImageFont.FreeTypeFont:
    path, index = FONTS[lang]
    f = ImageFont.truetype(path, size, index=index)
    if lang == "en":
        f.set_variation_by_name("Bold")  # SF Rounded는 가변 글꼴(첫 축이 굵기가 아니라 GRAD)
    return f


def background() -> Image.Image:
    bg = Image.new("RGB", (W, H))
    draw = ImageDraw.Draw(bg)
    for y in range(H):
        t = y / (H - 1)
        draw.line([(0, y), (W, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    return bg


def rounded(img: Image.Image, radius: int) -> Image.Image:
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, *img.size], radius, fill=255)
    out = img.convert("RGBA")
    out.putalpha(mask)
    return out


def compose(lang: str, name: str, title: str, subtitle: str) -> None:
    canvas = background()
    draw = ImageDraw.Draw(canvas)

    title_font, sub_font = font(lang, 104), font(lang, 50)
    y = 170
    draw.multiline_text((W / 2, y), title, font=title_font, fill="white", anchor="ma", align="center", spacing=22)
    y += draw.multiline_textbbox((W / 2, y), title, font=title_font, anchor="ma", spacing=22)[3] - y + 34
    draw.text((W / 2, y), subtitle, font=sub_font, fill=(255, 255, 255, 200), anchor="ma")

    # 화면은 기기 모양 그대로(둥근 모서리) 줄여 아래에 둔다
    shot = Image.open(RAW / lang / f"{name}.png").convert("RGB")
    scale = 0.78
    shot = shot.resize((round(shot.width * scale), round(shot.height * scale)), Image.LANCZOS)
    shot = rounded(shot, round(150 * scale))
    x, top = (W - shot.width) // 2, H - shot.height - 90

    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([x, top + 24, x + shot.width, top + shot.height + 24], round(150 * scale),
                                             fill=(0, 0, 0, 130))
    canvas = Image.alpha_composite(canvas.convert("RGBA"), shadow.filter(ImageFilter.GaussianBlur(40)))
    canvas.alpha_composite(shot, (x, top))

    dest = OUT / lang / f"{name}.png"
    dest.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(dest)  # App Store는 알파 채널이 있는 PNG를 받지 않는다
    print(dest.relative_to(ROOT))


if __name__ == "__main__":
    for lang, screens in CAPTIONS.items():
        for name, (title, subtitle) in screens.items():
            compose(lang, name, title, subtitle)
