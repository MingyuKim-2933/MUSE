from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os

W, H = 1080, 1350
BG      = (13, 10, 21)
CARD    = (26, 21, 38)
PURPLE  = (139, 106, 255)
PURPLE2 = (108, 74, 230)
WHITE   = (255, 255, 255)
GREY    = (150, 145, 165)

SRC = os.path.expanduser('~/muse/assets/store/ios')
OUT = os.path.expanduser('~/muse/assets/marketing/ig_post1')
FONT = '/System/Library/Fonts/AppleSDGothicNeo.ttc'

def f(size, idx=None):
    # AppleSDGothicNeo.ttc: 0=Thin 1=UltraLight 2=Light 3=Regular 4=Medium 5=SemiBold 6=Bold
    return ImageFont.truetype(FONT, size, index=idx if idx is not None else 6)

def grad_bg():
    """위쪽에 보라 글로우가 있는 어두운 배경"""
    im = Image.new('RGB', (W, H), BG)
    glow = Image.new('RGB', (W, H), BG)
    d = ImageDraw.Draw(glow)
    d.ellipse([-260, -560, W + 260, 520], fill=(58, 38, 112))
    glow = glow.filter(ImageFilter.GaussianBlur(190))
    return Image.blend(im, glow, 0.85)

def center(d, y, text, font, fill=WHITE, spacing=16):
    for line in text.split('\n'):
        w = d.textbbox((0, 0), line, font=font)[2]
        d.text(((W - w) // 2, y), line, font=font, fill=fill)
        y += font.size + spacing
    return y

def rounded(im, r):
    mask = Image.new('L', im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, im.size[0], im.size[1]], r, fill=255)
    out = Image.new('RGBA', im.size, (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)
    return out

def phone(name, height):
    """앱 스크린샷을 폰 프레임처럼 둥글게"""
    im = Image.open(f'{SRC}/{name}.png').convert('RGB')
    w = int(im.width * height / im.height)
    im = im.resize((w, height), Image.LANCZOS)
    return rounded(im, 46)

def shadow_paste(base, img, x, y):
    sh = Image.new('RGBA', base.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle(
        [x + 8, y + 20, x + img.width + 8, y + img.height + 20], 46, fill=(0, 0, 0, 150))
    sh = sh.filter(ImageFilter.GaussianBlur(28))
    base.alpha_composite(sh)
    base.alpha_composite(img.convert('RGBA'), (x, y))

def pill(d, x, y, text, font, fg=WHITE, bg=PURPLE2, padx=34, pady=18):
    w = d.textbbox((0, 0), text, font=font)[2]
    d.rounded_rectangle([x, y, x + w + padx * 2, y + font.size + pady * 2],
                        (font.size + pady * 2) // 2, fill=bg)
    d.text((x + padx, y + pady - 2), text, font=font, fill=fg)
    return w + padx * 2

# ---------- 1장: 후킹 ----------
c1 = grad_bg().convert('RGBA')
# 상단 워터마크 (아이콘 + MUSE)
icon = rounded(Image.open(os.path.expanduser('~/muse/assets/brand/icon_512.png')).resize((64, 64), Image.LANCZOS), 17)
c1.alpha_composite(icon, (72, 70))
d = ImageDraw.Draw(c1)
d.text((152, 84), 'MUSE', font=f(42), fill=WHITE)
y = center(d, 200, '지금', f(70), GREY)
y = center(d, y + 4, '친구는 무슨 노래\n듣고 있을까?', f(94), WHITE, spacing=24)
# 폰 상단만 보여주고 아래로 자연스럽게 흘리기
ph = phone('01_지금듣는중', 900)
shadow_paste(c1, ph, (W - ph.width) // 2, 560)
c1.convert('RGB').save(f'{OUT}/1.png', quality=95)

# ---------- 2장: 같은 곡 ----------
c2 = grad_bg().convert('RGBA')
d = ImageDraw.Draw(c2)
w = d.textbbox((0, 0), '실시간', font=f(40))[2]
pill(d, (W - (w + 68)) // 2, 118, '실시간', f(40))
y = center(d, 210, '같은 곡을 듣고 있으면\n바로 알려줘요', f(80), WHITE, spacing=22)
ph = phone('01_지금듣는중', 640)
shadow_paste(c2, ph, (W - ph.width) // 2, 470)
d = ImageDraw.Draw(c2)
center(d, 1180, '친구 피드에서 지금 재생 중인 곡이\n실시간으로 올라와요', f(42, 3), GREY, spacing=14)
c2.convert('RGB').save(f'{OUT}/2.png', quality=95)

# ---------- 3장: 플레이리스트 ----------
c3 = grad_bg().convert('RGBA')
d = ImageDraw.Draw(c3)
y = center(d, 130, '내 취향도\n한눈에 정리돼요', f(80), WHITE, spacing=22)
p1 = phone('03_감상통계', 560)
p2 = phone('02_플레이리스트', 560)
shadow_paste(c3, p1, 96, 470)
shadow_paste(c3, p2, W - p2.width - 96, 470)
d = ImageDraw.Draw(c3)
center(d, 1120, '주간 감상 통계 · 플레이리스트\n공개 범위는 직접 고를 수 있어요', f(42, 3), GREY, spacing=14)
c3.convert('RGB').save(f'{OUT}/3.png', quality=95)

# ---------- 4장: CTA ----------
c4 = grad_bg().convert('RGBA')
icon = rounded(Image.open(os.path.expanduser('~/muse/assets/brand/icon_512.png')).resize((260, 260), Image.LANCZOS), 64)
c4.alpha_composite(icon, ((W - 260) // 2, 300))
d = ImageDraw.Draw(c4)
y = center(d, 620, 'MUSE', f(120), WHITE)
y = center(d, y + 4, '친구들이 지금 듣는 노래', f(52, 3), GREY)
bw = 620
d.rounded_rectangle([(W - bw) // 2, 900, (W + bw) // 2, 1010], 55, fill=PURPLE2)
t = 'Play 스토어에서 다운로드'
tw = d.textbbox((0, 0), t, font=f(46))[2]
d.text(((W - tw) // 2, 934), t, font=f(46), fill=WHITE)
center(d, 1090, 'iOS 버전은 곧 만나요', f(40, 3), GREY)
center(d, 1215, '@muse_app_official', f(42), PURPLE)
c4.convert('RGB').save(f'{OUT}/4.png', quality=95)

print('saved 4 cards to', OUT)
