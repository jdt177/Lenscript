"""Generate Lenscript launcher icons in the Graphite & Silver palette.

Outputs legacy ic_launcher.png (48/72/96/144/192) and adaptive
ic_launcher_foreground.png (108/162/216/324/432) under android res mipmaps.
Run: python tools/make_launcher_icon.py
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, "android", "app", "src", "main", "res")

W = 1024
BG_TOP = (0x39, 0x3C, 0x42)
BG_BOTTOM = (0x19, 0x1A, 0x1D)
SILVER_BRIGHT = (0xE8, 0xEC, 0xF2)
SILVER = (0xD4, 0xDA, 0xE3)


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def gradient(w, h, top, bottom):
    img = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        c = lerp(top, bottom, y / max(1, h - 1))
        d.line([(0, y), (w, y)], fill=c + (255,))
    return img


def sparkle_polygon(cx, cy, r, inner=0.235, points=4):
    pts = []
    for i in range(points):
        a = math.radians(-90 + i * 360 / points)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
        a2 = math.radians(-90 + i * 360 / points + 360 / (2 * points))
        pts.append((cx + r * inner * math.cos(a2), cy + r * inner * math.sin(a2)))
    return pts


def draw_sparkle(canvas, cx, cy, r):
    glow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    ImageDraw.Draw(glow).polygon(sparkle_polygon(cx, cy, r * 1.12), fill=SILVER + (70,))
    glow = glow.filter(ImageFilter.GaussianBlur(r * 0.16))
    canvas.alpha_composite(glow)

    mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(mask).polygon(sparkle_polygon(cx, cy, r), fill=255)
    # soften edges slightly
    mask = mask.filter(ImageFilter.GaussianBlur(1.2))
    grad = gradient(W, W, SILVER_BRIGHT, SILVER)
    canvas.paste(grad, (0, 0), mask)


def build_legacy():
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    bg = gradient(W, W, BG_TOP, BG_BOTTOM)
    mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, W - 1, W - 1], radius=210, fill=255)
    img.paste(bg, (0, 0), mask)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([10, 10, W - 11, W - 11], radius=200,
                        outline=(255, 255, 255, 34), width=3)
    draw_sparkle(img, W / 2, W / 2, 300)
    return img


def build_foreground():
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    draw_sparkle(img, W / 2, W / 2, 285)
    return img


LEGACY_SIZES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
FG_SIZES = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}


def save(img, folder, name, size):
    out_dir = os.path.join(RES, folder)
    os.makedirs(out_dir, exist_ok=True)
    img.resize((size, size), Image.LANCZOS).save(os.path.join(out_dir, name), "PNG")


def main():
    legacy = build_legacy()
    fg = build_foreground()
    for folder, size in LEGACY_SIZES.items():
        save(legacy, f"mipmap-{folder}", "ic_launcher.png", size)
    for folder, size in FG_SIZES.items():
        save(fg, f"mipmap-{folder}", "ic_launcher_foreground.png", size)
    # preview for docs
    prev_dir = os.path.join(ROOT, "docs", "theme_backup")
    legacy.resize((512, 512), Image.LANCZOS).save(os.path.join(prev_dir, "launcher_preview.png"))
    print("done: legacy + adaptive icons written")


if __name__ == "__main__":
    main()
