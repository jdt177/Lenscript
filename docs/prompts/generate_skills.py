# -*- coding: utf-8 -*-
"""Generate Lenscript built-in Skill JSON files from the v2 prompt library."""
import json, os

BASE = r"F:\Harness\APPs\Lenscript_Flutter"
lib = json.load(open(os.path.join(BASE, r"docs\prompts\prompt_library_v2.json"), encoding="utf-8"))
byid = {s["id"]: s for s in lib["skills"]}

# id -> (slug, category, cover)
SEL = {
    "p01": ("natural_retouch", "人像", "cn_base_portrait.png"),
    "p17": ("japanese_fresh", "人像", "cn_japanese_fresh.png"),
    "p18": ("korean_idphoto", "人像", "cn_korean_idphoto.png"),
    "p09": ("kodak_portra", "复古", "cn_kodak_portra.png"),
    "p12": ("retro_80s", "复古", "cn_retro_80s.png"),
    "p16": ("hongkong_90s", "复古", "cn_hongkong_90s.png"),
    "p23": ("xhs_doodle", "创意", "cn_xhs_doodle.png"),
    "p26": ("ghibli", "创意", "cn_ghibli.png"),
    "p33": ("triptych", "合成", "cn_triptych.png"),
    "p41": ("old_photo_restore", "修复", "obj_oldphoto.png"),
    "p47": ("product_photo", "电商", "obj_product.png"),
    "p50": ("food_shot", "电商", "obj_food.png"),
}

outdir = os.path.join(BASE, "assets", "skills")
written = []
for pid, (slug, cat, cover) in SEL.items():
    s = byid[pid]
    prompt = s["prompt"].strip() + "\n\n用户补充要求（可留空）：{{user_prompt}}"
    skill = {
        "id": "lenscript.v2." + slug,
        "version": "1.0.0",
        "title": s["title"],
        "category": cat,
        "summary": s["scene"],
        "description": s["scene"] + " 适用模型：" + "、".join(s["models"]) + "。",
        "source": {"type": "curated", "author": "Lenscript", "url": None, "license": "整理"},
        "promptTemplate": prompt,
        "negativePrompt": s["negative"],
        "variables": [{"key": "user_prompt", "label": "补充要求", "type": "text", "default": "", "required": False}],
        "requires": ["image_input", "image_output", "image_edit"],
        "tags": s.get("tags", []),
        "coverAsset": "assets/skills/covers/" + cover,
        "enabled": True,
    }
    fn = os.path.join(outdir, "v2_" + slug + ".json")
    with open(fn, "w", encoding="utf-8") as f:
        json.dump(skill, f, ensure_ascii=False, indent=2)
    written.append("assets/skills/v2_" + slug + ".json")

print("written %d:" % len(written))
for w in written:
    print(w)
