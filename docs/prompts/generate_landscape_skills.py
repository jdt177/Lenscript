# -*- coding: utf-8 -*-
"""把风景/旅行提示词库中选定的条目生成为 App 内置技能 JSON。"""
import json, os

BASE = r"F:\Harness\APPs\Lenscript_Flutter"
lib = json.load(open(os.path.join(BASE, "docs", "prompts", "prompt_library_landscape.json"), encoding="utf-8"))
by_id = {s["id"]: s for s in lib["skills"]}

# lid, app 分类, 封面文件名, 可选标题覆盖
SELECT = [
    ("L01", "风景",   "cover_L01_clear.png",        "自然通透调色"),
    ("L04", "风景",   "cover_L04_sky.png",          "天空替换·换天"),
    ("L07", "风格化", "cover_L07_tealorange.png",   "电影感青橙风光"),
    ("L09", "风格化", "cover_L09_shinkai.png",      "新海诚动漫天空"),
    ("L11", "风格化", "cover_L11_film.png",         "胶片风光"),
    ("L13", "风格化", "cover_L13_ink.png",          "水墨山水国风"),
    ("L16", "风景",   "cover_L16_snow.png",         "雪国冬日"),
    ("L20", "风景",   "cover_L20_lakereflection.png", "雪山湖倒影"),
    ("L21", "旅行",   "cover_L21_triptych.png",     "电影感三宫格"),
    ("L23", "旅行",   "cover_L23_postcard.png",     "水彩旅行明信片"),
    ("L29", "航拍",   "cover_L29_aerial.png",       "无人机航拍风光"),
    ("L30", "街拍",   "cover_L30_street.png",       "电影感城市街拍"),
]

outdir = os.path.join(BASE, "assets", "skills")
written = []
for lid, cat, cover, title in SELECT:
    s = by_id[lid]
    slug = "lenscript.land.%s" % lid.lower()
    desc = "%s 适用模型：%s。" % (s["scene"], "、".join(s["models"]))
    data = {
        "id": slug,
        "version": "1.0.0",
        "title": title,
        "category": cat,
        "summary": s["scene"],
        "description": desc,
        "source": {"type": "curated", "author": "Lenscript", "url": None, "license": "整理"},
        "promptTemplate": s["prompt"].strip() + "\n\n用户补充要求（可留空）：{{user_prompt}}",
        "negativePrompt": s["negative"],
        "variables": [{"key": "user_prompt", "label": "补充要求", "type": "text", "default": "", "required": False}],
        "requires": ["image_input", "image_output", "image_edit"],
        "tags": list(dict.fromkeys(s["tags"] + [cat])),
        "coverAsset": "assets/skills/covers/%s" % cover,
        "enabled": True,
    }
    fn = os.path.join(outdir, "v2land_%s.json" % lid.lower())
    with open(fn, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    written.append(os.path.basename(fn))
    print("wrote", os.path.basename(fn), "|", title, "|", cat)

print("TOTAL", len(written))
