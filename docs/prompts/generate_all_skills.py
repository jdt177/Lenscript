# -*- coding: utf-8 -*-
"""把「提示词库 v2(50 条人像/创意)」与「风景旅行(30 条)」中尚未内置的条目全部生成为 App 内置技能 JSON。

- 已内置的 12 个人像/创意 + 12 个风景/旅行 跳过，避免重复。
- 无参考封面的技能 coverAsset 置空，App 会显示占位图，后续可补。
"""
import json, os

BASE = r"F:\Harness\APPs\Lenscript_Flutter"
OUT = os.path.join(BASE, "assets", "skills")

# 已存在的 12 个人像/创意技能对应的提示词 id
EXIST_V2 = {"p01", "p17", "p18", "p09", "p12", "p16", "p23", "p26", "p33", "p41", "p47", "p50"}
# 已存在的 12 个风景技能
EXIST_LAND = {"L01", "L04", "L07", "L09", "L11", "L13", "L16", "L20", "L21", "L23", "L29", "L30"}


def map_v2(c):
    if "人像" in c: return "人像"
    if "胶片" in c: return "复古"
    if "日韩" in c: return "人像"
    if "创意" in c: return "创意"
    if "构图" in c: return "合成"
    if "修复" in c: return "修复"
    if "电商" in c: return "电商"
    return "创意"


def map_land(c):
    if "美化" in c: return "风景"
    if "风格化" in c: return "风格化"
    if "季节" in c: return "风景"
    if "旅行" in c: return "旅行"
    if "街拍" in c: return "街拍"
    if "航拍" in c: return "航拍"
    return "风景"


def build(lib_path, prefix, id_prefix, mapcat, skip):
    lib = json.load(open(lib_path, encoding="utf-8"))
    written = []
    for s in lib["skills"]:
        lid = s["id"]
        if lid in skip:
            continue
        cat = mapcat(s["category"])
        desc = "%s 适用模型：%s。" % (s.get("scene", ""), "、".join(s.get("models", [])))
        data = {
            "id": "%s.%s" % (id_prefix, lid.lower()),
            "version": "1.0.0",
            "title": s["title"],
            "category": cat,
            "summary": s.get("scene", s["title"]),
            "description": desc,
            "source": {"type": "curated", "author": "Lenscript", "url": None, "license": "整理"},
            "promptTemplate": s["prompt"].strip() + "\n\n用户补充要求（可留空）：{{user_prompt}}",
            "negativePrompt": s.get("negative", ""),
            "variables": [{"key": "user_prompt", "label": "补充要求", "type": "text", "default": "", "required": False}],
            "requires": ["image_input", "image_output", "image_edit"],
            "tags": list(dict.fromkeys(list(s.get("tags", [])) + [cat])),
            "coverAsset": None,
            "enabled": True,
        }
        fn = os.path.join(OUT, "%s_%s.json" % (prefix, lid.lower()))
        with open(fn, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=2)
        written.append(os.path.basename(fn))
    return written


v2 = build(os.path.join(BASE, "docs", "prompts", "prompt_library_v2.json"),
           "v2all", "lenscript.v2", map_v2, EXIST_V2)
land = build(os.path.join(BASE, "docs", "prompts", "prompt_library_landscape.json"),
             "v2land", "lenscript.land", map_land, EXIST_LAND)

print("v2 new:", len(v2), "land new:", len(land), "total new:", len(v2) + len(land))
for n in v2 + land:
    print("  ", n)
