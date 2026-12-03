"""把用户提供的方形图标写入 Android mipmap（legacy + adaptive foreground）。"""
import os
from PIL import Image

SRC = r"C:\Users\JDT\.dsh\attachments\v1\objects\f7\f7fd0894402ce5a5aef79afde76df1e70777da4633dfad06c3140707a3b2c811"
RES = r"F:\Harness\APPs\Lenscript_Flutter\android\app\src\main\res"
LIGHT = (242, 243, 247)
LEGACY = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
FGSIZE = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}


def load_source():
    im = Image.open(SRC).convert("RGB")
    px = im.load()
    w, h = im.size
    # 把圆角外的纯黑区域铺成与图标底色一致的浅色，避免出现黑角。
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            if r < 22 and g < 22 and b < 22:
                px[x, y] = LIGHT
    return im


def main():
    src = load_source()
    os.makedirs(os.path.dirname(os.path.join(RES, "..")), exist_ok=True)
    for name, size in LEGACY.items():
        d = os.path.join(RES, f"mipmap-{name}")
        os.makedirs(d, exist_ok=True)
        src.resize((size, size), Image.LANCZOS).save(os.path.join(d, "ic_launcher.png"))
    for name, size in FGSIZE.items():
        d = os.path.join(RES, f"mipmap-{name}")
        canvas = Image.new("RGB", (size, size), LIGHT)
        inner = int(size * 0.82)
        art = src.resize((inner, inner), Image.LANCZOS)
        off = (size - inner) // 2
        canvas.paste(art, (off, off))
        canvas.convert("RGBA").save(os.path.join(d, "ic_launcher_foreground.png"))
    # 备份源图 / 预览
    out = r"F:\Harness\APPs\Lenscript_Flutter\docs\theme_backup"
    os.makedirs(out, exist_ok=True)
    src.save(os.path.join(out, "app_icon_source.png"))
    src.resize((512, 512), Image.LANCZOS).save(os.path.join(out, "launcher_new_preview.png"))
    print("done")


if __name__ == "__main__":
    main()
