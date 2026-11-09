#!/usr/bin/env python3
"""App Store 스크린샷 합성: 찍은 화면(build/appstore/raw/<언어>)을 기기 프레임에 넣고 제목을 얹는다.
결과: build/appstore/<규격>/<언어>/<번호>.png — 6.3"(필수, 1206×2622)와 6.9"(1320×2868).
iPhone Duo는 raw-duo-outer(바깥 1398×2034)·raw-duo-inner(안쪽 펼침 2853×2007)를 찍어 두면 duo-outer·duo-inner로 함께 만든다.
참고한 원칙: 한 장에 메시지 하나·짧은 제목·앞 2~3장에 핵심, 같은 배경·글꼴·프레임으로 일관되게.
"""
import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "build/appstore"
# 찍은 폴더 → 그릴 크기, 내보낼 규격, 기기 배율, Dynamic Island 여부. 6.9"로 그린 뒤 6.3"는 줄인다(가로세로 비율이 같다)
SETS = {
    "raw": ((1320, 2868), {"6.9": (1320, 2868), "6.3": (1206, 2622)}, 0.8, True),
    # 듀오는 Touch ID라 Dynamic Island가 없다. 안쪽은 펼친(가로) 화면
    "raw-duo-outer": ((1398, 2034), {"duo-outer": (1398, 2034)}, 0.74, False),
    "raw-duo-inner": ((2853, 2007), {"duo-inner": (2853, 2007)}, 0.8, False),
}

# 앱 아이콘의 세이지(Theme.prominent)에서 어두운 초록으로. 어두운 앱 화면이 또렷하게 떠 보인다
TOP, BOTTOM = (0x44, 0x70, 0x52), (0x16, 0x26, 0x1C)
ICON = ROOT / "App/Assets.xcassets/AppMark.imageset/AppMark@3x.png"

FONTS = {
    "ko": {"bold": ("/System/Library/Fonts/AppleSDGothicNeo.ttc", 6), "regular": ("/System/Library/Fonts/AppleSDGothicNeo.ttc", 2)},
    "en": {"bold": ("/System/Library/Fonts/SFNSRounded.ttf", "Bold"), "regular": ("/System/Library/Fonts/SFNSRounded.ttf", "Medium")},
    "ja": {"bold": ("/System/Library/Fonts/ヒラギノ角ゴシック W7.ttc", 0), "regular": ("/System/Library/Fonts/ヒラギノ角ゴシック W4.ttc", 0)},
}

# 제목은 두 줄 이내·한 줄 5단어 안팎, 부제는 한 줄
CAPTIONS = {
    "ko": {
        "1-timeline": ("결제되기 전에\n미리 알려 드려요", "무료 체험·자동 갱신 해지 마감 알림"),
        "2-calendar": ("이번 달 마감,\n한눈에", "날짜를 누르면 그날 마감이 보여요"),
        "3-screenshot": ("스크린샷 한 장이면\n등록 끝", "날짜와 금액은 앱이 읽어요"),
        "4-spending": ("한 달 구독료,\n어디에 쓰고 있을까", "분야별로 나눠 보여 줘요"),
        "5-services": ("자주 쓰는 서비스는\n골라서 바로", "넷플릭스·쿠팡·티빙까지"),
        "6-notifications": ("며칠 전에 알릴지\n내가 정해요", "서버 없이 기기 안에서만 처리해요"),
    },
    "en": {
        "1-timeline": ("Know before\nyou’re charged", "Free trial and renewal reminders"),
        "2-calendar": ("Every deadline\nat a glance", "Tap a day to see what’s due"),
        "3-screenshot": ("One screenshot.\nThat’s it.", "Dates and prices are read for you"),
        "4-spending": ("See where\nyour money goes", "Monthly spending by category"),
        "5-services": ("Popular services,\none tap away", "Netflix, Spotify, ChatGPT and more"),
        "6-notifications": ("Remind me\nyour way", "Everything stays on your iPhone"),
    },
    "ja": {
        "1-timeline": ("請求される前に\nお知らせ", "無料体験・自動更新の解約期限を通知"),
        "2-calendar": ("今月の期限が\nひと目でわかる", "日付をタップするとその日の期限を表示"),
        "3-screenshot": ("スクショ1枚で\n登録完了", "日付と金額はアプリが読み取ります"),
        "4-spending": ("毎月のサブスク代、\n何に使ってる？", "カテゴリ別に分けて表示します"),
        "5-services": ("よく使うサービスは\n選ぶだけ", "U-NEXT・Netflix・Amazonプライムも"),
        "6-notifications": ("何日前に知らせるか\n自分で決める", "データは端末内だけで処理します"),
    },
}

# 1번 화면에 띄우는 알림. 제목은 앱 이름, 본문은 앱의 번역 문구 그대로(Reminders.body)
BANNERS = {
    "ko": ("며칠남았지?", "밀리의 서재: 오늘까지 해지하지 않으면 유료로 바뀌어요. (₩9,900)", "지금"),
    "en": ("Days Left?", "Duolingo: If you don't cancel today, it becomes a paid subscription. ($12.99)", "now"),
    "ja": ("あと何日？", "Kindle Unlimited: 今日中に解約しないと有料に切り替わります。(¥980)", "今"),
}


def font(lang: str, weight: str, size: int) -> ImageFont.FreeTypeFont:
    path, which = FONTS[lang][weight]
    if isinstance(which, str):  # SF Rounded는 가변 글꼴이라 이름으로 굵기를 고른다
        f = ImageFont.truetype(path, size)
        f.set_variation_by_name(which)
        return f
    return ImageFont.truetype(path, size, index=which)


def background(W: int, H: int) -> Image.Image:
    bg = Image.new("RGB", (W, H))
    draw = ImageDraw.Draw(bg)
    for y in range(H):
        t = (y / (H - 1)) ** 0.8
        draw.line([(0, y), (W, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    # 제목 뒤에 은은한 빛
    glow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(glow).ellipse([-200, -500, W + 200, 900], fill=60)
    bg.paste(Image.new("RGB", (W, H), (0x9C, 0xC4, 0xA4)), mask=glow.filter(ImageFilter.GaussianBlur(160)))
    return bg


def wrap(text: str, f: ImageFont.FreeTypeFont, width: int) -> list[str]:
    """영어·한국어는 띄어쓰기 단위, 띄어쓰기가 없는 일본어는 글자 단위로 나누되 금액("(¥980)")은 끊지 않는다"""
    lines, line = [], ""
    spaced = text.isascii() or re.search("[가-힣]", text)
    tokens = re.findall(r"\S+\s*", text) if spaced else re.findall(r"[(₩¥$]?[!-~]+|\s+|.", text)
    for token in tokens:
        candidate = line + token
        if f.getlength(candidate) <= width:
            line = candidate
        else:
            lines.append(line.rstrip())
            line = token.lstrip()
    return lines + [line.rstrip()]


def device(shot: Image.Image, scale: float, island: bool) -> Image.Image:
    """화면을 검은 테두리·Dynamic Island가 있는 기기 모양으로 감싼다"""
    screen = shot.resize((round(shot.width * scale), round(shot.height * scale)), Image.LANCZOS)
    bezel, radius = round(30 * scale), round(186 * scale)
    w, h = screen.width + bezel * 2, screen.height + bezel * 2
    body = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(body)
    draw.rounded_rectangle([0, 0, w - 1, h - 1], radius + bezel, fill=(12, 12, 12, 255), outline=(70, 70, 70, 255),
                           width=max(2, round(4 * scale)))
    mask = Image.new("L", screen.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, *screen.size], radius, fill=255)
    body.paste(screen, (bezel, bezel), mask)
    if not island:
        return body
    island_w, island_h = round(378 * scale), round(111 * scale)
    top = bezel + round(33 * scale)
    draw.rounded_rectangle([(w - island_w) / 2, top, (w + island_w) / 2, top + island_h], island_h / 2, fill=(0, 0, 0, 255))
    return body


def banner(lang: str, width: int) -> Image.Image:
    """iOS 알림 배너(어두운 유리 느낌)"""
    title, body, time = BANNERS[lang]
    pad, icon_size = 40, 112
    f_app, f_title, f_body = font(lang, "regular", 38), font(lang, "bold", 46), font(lang, "regular", 44)
    lines = wrap(body, f_body, width - pad * 3 - icon_size)
    height = pad * 2 + 60 + len(lines) * 58
    card = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(card)
    draw.rounded_rectangle([0, 0, width - 1, height - 1], 64, fill=(40, 42, 40, 215), outline=(255, 255, 255, 40), width=2)
    icon = Image.open(ICON).convert("RGBA").resize((icon_size, icon_size), Image.LANCZOS)
    mask = Image.new("L", icon.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, icon_size, icon_size], 26, fill=255)
    card.paste(icon, (pad, pad), mask)
    x = pad * 2 + icon_size
    draw.text((x, pad), title, font=f_title, fill="white")
    draw.text((width - pad, pad + 6), time, font=f_app, fill=(255, 255, 255, 150), anchor="ra")
    for i, line in enumerate(lines):
        draw.text((x, pad + 60 + i * 58), line, font=f_body, fill=(255, 255, 255, 230))
    return card


def shadow(canvas: Image.Image, box: tuple[int, int, int, int], radius: int, blur: int, alpha: int) -> Image.Image:
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).rounded_rectangle(box, radius, fill=(0, 0, 0, alpha))
    return Image.alpha_composite(canvas, layer.filter(ImageFilter.GaussianBlur(blur)))


def compose(raw: str, lang: str, name: str, title: str, subtitle: str) -> Image.Image:
    (W, H), _, scale, island = SETS[raw]
    canvas = background(W, H).convert("RGBA")
    draw = ImageDraw.Draw(canvas)

    y = 200
    title_font = font(lang, "bold", 118 if lang != "ja" else 104)
    draw.multiline_text((W / 2, y), title, font=title_font, fill="white", anchor="ma", align="center", spacing=26)
    y = draw.multiline_textbbox((W / 2, y), title, font=title_font, anchor="ma", spacing=26)[3] + 40
    draw.text((W / 2, y), subtitle, font=font(lang, "regular", 50), fill=(255, 255, 255, 190), anchor="ma")

    # 화면 글씨가 읽히도록 기기를 크게 두고, 아래(탭 바 쪽)는 화면 밖으로 잘리게 둔다
    phone = device(Image.open(OUT / raw / lang / f"{name}.png").convert("RGB"), scale, island)
    x, top = (W - phone.width) // 2, y + 120
    canvas = shadow(canvas, (x, top + 30, x + phone.width, top + phone.height + 30), 160, 50, 150)
    canvas.alpha_composite(phone, (x, top))

    if name == "1-timeline":
        card = banner(lang, min(phone.width + 60, 1180))
        # 월 구독료 카드 제목이 배너 경계에 반쯤 걸리지 않게, 실제 배너처럼 상태 막대 바로 아래에 둔다
        bx, by = (W - card.width) // 2, top + 180
        canvas = shadow(canvas, (bx, by + 20, bx + card.width, by + card.height + 20), 64, 40, 160)
        # 실제 알림처럼 배너 아래를 흐리게 해 겹친 글자가 비치지 않게 한다
        box = (bx, by, bx + card.width, by + card.height)
        mask = Image.new("L", card.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, *card.size], 64, fill=255)
        canvas.paste(canvas.crop(box).filter(ImageFilter.GaussianBlur(28)), box[:2], mask)
        canvas.alpha_composite(card, (bx, by))
    return canvas.convert("RGB")  # App Store는 알파 채널이 있는 PNG를 받지 않는다


if __name__ == "__main__":
    for raw, (canvas_size, sizes, _, _) in SETS.items():
        if not (OUT / raw).exists():
            continue
        for lang, screens in CAPTIONS.items():
            for name, (title, subtitle) in screens.items():
                image = compose(raw, lang, name, title, subtitle)
                for size, dims in sizes.items():
                    dest = OUT / size / lang / f"{name}.png"
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    (image if dims == canvas_size else image.resize(dims, Image.LANCZOS)).save(dest)
                print(f"{raw}: {lang}/{name}")
