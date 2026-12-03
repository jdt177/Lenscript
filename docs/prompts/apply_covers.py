# -*- coding: utf-8 -*-
"""（备用）把 56 张补全封面写回技能 JSON 的 coverAsset 字段。

注意：本脚本会修改 assets/skills/*.json（等于整合进 App）。当前按用户要求**未执行**，
留给后续在 App 侧统一整合时使用：`python docs/prompts/apply_covers.py`
"""
import json, os

BASE = r"F:\Harness\APPs\Lenscript_Flutter"
MAP = json.load(open(os.path.join(BASE, "docs", "prompts", "cover_assets_map.json"), encoding="utf-8"))

changed = 0
for fid, cover in MAP.items():
    path = os.path.join(BASE, "assets", "skills", fid + ".json")
    if not os.path.exists(path):
        print("missing json", fid); continue
    d = json.load(open(path, encoding="utf-8"))
    if d.get("coverAsset") == cover:
        continue
    d["coverAsset"] = cover
    json.dump(d, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    changed += 1
print("updated", changed, "skills -> coverAsset set")
