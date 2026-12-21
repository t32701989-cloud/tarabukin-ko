"""Bakes the stud textures (section 5 of the brief): python3 tools/textures.py

Every image is 256 x 256 px, opaque, and covers 8 x 8 studs:
2 x 2 checker squares (4 x 4 studs each), one stud bump per 1 x 1 stud.
  kind "flat": floors and grass tops  (5.2)
  kind "wall": dirt walls, grass sides and drips (5.3), raised and recessed bumps alternate
Output: textures/wNN_<surface>.png, 6 per world, 90 in total.
"""
import os
from PIL import Image, ImageDraw, ImageFilter
from themes import WORLDS, floor_colors, is_green

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "textures")
SS = 4                 # supersampling
PX = 32 * SS           # pixels per stud while drawing
N = 8                  # studs per image side
STUD = 0.46            # bump width, share of a stud
RAD = 0.09             # bump corner radius, share of a stud


def mix(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def mul(c, k):
    return tuple(max(0, min(255, round(v * k))) for v in c)


def checker(light, dark):
    img = Image.new("RGB", (N * PX, N * PX), light)
    d = ImageDraw.Draw(img)
    half = 4 * PX
    d.rectangle([half, 0, 2 * half - 1, half - 1], fill=dark)
    d.rectangle([0, half, half - 1, 2 * half - 1], fill=dark)
    return img


def base_at(light, dark, sx, sy):
    return dark if ((sx // 4) + (sy // 4)) % 2 == 1 else light


def stud_box(sx, sy):
    w = STUD * PX
    x0 = sx * PX + (PX - w) / 2
    y0 = sy * PX + (PX - w) / 2
    return x0, y0, x0 + w, y0 + w


def flat(light, dark, ring_tone):
    """Floor / grass top: rounded square, soft darker ring just inside the edge, face barely darker."""
    img = checker(light, dark)
    d = ImageDraw.Draw(img)
    r = RAD * PX
    ring = max(2, round(0.07 * PX))
    for sy in range(N):
        for sx in range(N):
            base = base_at(light, dark, sx, sy)
            x0, y0, x1, y1 = stud_box(sx, sy)
            d.rounded_rectangle([x0, y0, x1, y1], radius=r, fill=mix(base, ring_tone, 0.30))
            d.rounded_rectangle([x0 + ring, y0 + ring, x1 - ring, y1 - ring], radius=max(1, r - ring), fill=mul(base, 0.975))
            # a faint light rim on the upper inside
            d.line([x0 + ring + 2, y0 + ring + 1, x1 - ring - 2, y0 + ring + 1], fill=mix(base, (255, 255, 255), 0.18), width=max(1, ring // 2))
    return img


def wall(light, dark, ring_tone):
    """Walls, grass sides, drips: raised and recessed bumps alternate like a chessboard."""
    img = checker(light, dark)
    d = ImageDraw.Draw(img)
    r = RAD * PX
    lip = max(2, round(0.08 * PX))
    for sy in range(N):
        for sx in range(N):
            base = base_at(light, dark, sx, sy)
            x0, y0, x1, y1 = stud_box(sx, sy)
            if (sx + sy) % 2 == 0:
                # raised: soft shadow below, face, light top lip
                d.rounded_rectangle([x0, y0 + lip * 1.4, x1, y1 + lip * 1.4], radius=r, fill=mix(base, ring_tone, 0.38))
                d.rounded_rectangle([x0, y0, x1, y1], radius=r, fill=mul(base, 1.03))
                d.rounded_rectangle([x0, y0, x1, y0 + lip * 1.6], radius=r, fill=mix(base, (255, 255, 255), 0.30))
                d.rectangle([x0, y0 + lip * 0.9, x1, y0 + lip * 1.6], fill=mul(base, 1.03))
            else:
                # recessed: darker face, dark top inner edge, light bottom lip
                d.rounded_rectangle([x0, y0, x1, y1], radius=r, fill=mix(base, ring_tone, 0.30))
                d.rounded_rectangle([x0, y0, x1, y0 + lip * 1.5], radius=r, fill=mix(base, ring_tone, 0.55))
                d.rectangle([x0, y0 + lip * 0.9, x1, y0 + lip * 1.5], fill=mix(base, ring_tone, 0.55))
                d.rounded_rectangle([x0, y1 - lip * 1.2, x1, y1], radius=r, fill=mix(base, (255, 255, 255), 0.28))
                d.rectangle([x0, y1 - lip * 1.2, x1, y1 - lip * 0.7], fill=mix(base, (255, 255, 255), 0.28))
    return img


def finish(img):
    img = img.filter(ImageFilter.GaussianBlur(radius=SS * 0.55))
    return img.resize((256, 256), Image.LANCZOS).convert("RGB")


def tone_for(c):
    return mul(c, 0.42) if not is_green(c) else (28, 92, 30)


def neutral(c):
    # neutral semi-dark ring: darker grey of the same brightness, never tinted
    return (40, 40, 44)


def surfaces(w):
    """name -> (kind, light, dark) for world w."""
    _, _, _, _, dirt, grass = WORLDS[w - 1]
    out = {}
    for f in (1, 2, 3):
        l, d = floor_colors(w, f)
        out["floor%d" % f] = ("flat", l, d)
    out["dirt"] = ("wall", dirt[0], dirt[1])
    out["grasstop"] = ("flat", grass[0], grass[1])
    out["grassside"] = ("wall", grass[0], grass[1])
    return out


def ring_tone(kind, light):
    if is_green(light):
        return (30, 96, 32)
    return neutral(light) if kind == "flat" else mul(light, 0.45)


def build_all():
    os.makedirs(OUT, exist_ok=True)
    names = []
    for w in range(1, len(WORLDS) + 1):
        for name, (kind, l, d) in surfaces(w).items():
            img = (flat if kind == "flat" else wall)(l, d, ring_tone(kind, l))
            fn = "w%02d_%s.png" % (w, name)
            finish(img).save(os.path.join(OUT, fn), optimize=True)
            names.append(fn)
    return names


if __name__ == "__main__":
    n = build_all()
    print(len(n), "textures ->", os.path.normpath(OUT))
