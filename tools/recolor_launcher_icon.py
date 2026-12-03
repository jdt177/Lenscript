"""Recolor the ORIGINAL Lenscript launcher icon from gold to silver (Graphite & Silver).

Keeps the original artwork (aperture ring + quotation marks) unchanged;
only remaps:
  * gold pixels  -> silver (#D4DAE3 family, preserving shading)
  * black background -> graphite #191A1D (legacy icon only)
Run: python tools/recolor_launcher_icon.py
"""
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, "android", "app", "src", "main", "res")
OLD = os.path.join(ROOT, "docs", "theme_backup", "launcher_old")

SILVER_TOP = (0xE8, 0xEC, 0xF2)
GRAPHITE = (0x19, 0x1A, 0x1D)


def is_gold(r, g, b):
    return r > 80 and g > 55 and b < 140 and r > b + 30 and r >= g


def recolor(px, black_to_graphite):
    r, g, b, a = px
    if a == 0:
        return px
    if is_gold(r, g, b) and a > 30:
        lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
        # bright gold ~0.80 luminance -> ~1.0 factor
        t = max(0.0, min(1.0, lum / 0.80))
        f = 0.42 + 0.58 * t
        return (round(SILVER_TOP[0] * f), round(SILVER_TOP[1] * f),
                round(SILVER_TOP[2] * f), a)
    if black_to_graphite and max(r, g, b) < 12:
        return (*GRAPHITE, a)
    return px


def process(src, dst, black_to_graphite):
    im = Image.open(src).convert("RGBA")
    out = Image.new("RGBA", im.size)
    out.putdata([recolor(p, black_to_graphite) for p in im.getdata()])
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    out.save(dst, "PNG")
    return out


def main():
    folders = ["mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi"]
    for d in folders:
        process(os.path.join(OLD, f"mipmap-{d}", "ic_launcher.png"),
                os.path.join(RES, f"mipmap-{d}", "ic_launcher.png"), True)
        process(os.path.join(OLD, f"mipmap-{d}", "ic_launcher_foreground.png"),
                os.path.join(RES, f"mipmap-{d}", "ic_launcher_foreground.png"), False)
    # preview
    preview = Image.open(os.path.join(RES, "mipmap-xxxhdpi", "ic_launcher.png"))
    preview.resize((512, 512), Image.LANCZOS).save(
        os.path.join(ROOT, "docs", "theme_backup", "launcher_preview.png"))
    print("done: original artwork recolored to silver")


if __name__ == "__main__":
    main()
