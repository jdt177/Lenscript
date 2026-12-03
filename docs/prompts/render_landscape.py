# -*- coding: utf-8 -*-
import json, io

src = r"F:\Harness\APPs\Lenscript_Flutter\docs\prompts\prompt_library_landscape.json"
out = r"F:\Harness\APPs\Lenscript_Flutter\docs\prompts\提示词库_风景旅行_v1.md"

d = json.load(open(src, encoding="utf-8"))
skills = d["skills"]
meta = d["meta"]

order = []
for s in skills:
    if s["category"] not in order:
        order.append(s["category"])

buf = io.StringIO()
buf.write(f"# Lenscript 提示词库 · 风景旅行篇（{len(skills)} 条 · 完整精确版）\n\n")
buf.write(f"> 版本：{meta['version']}　日期：{meta['date']}　模型：{', '.join(meta['models'])}\n")
buf.write("> 聚焦**风景美化 / 风光风格化 / 季节地貌 / 旅行版式**；每条给完整可直接用提示词；`【】`/变量为可替换项；`负面` 为追加负面词；`画幅` 为建议尺寸。\n")
buf.write("> 结构化版本：`prompt_library_landscape.json`（可导入 Lenscript 技能库）。\n\n")

buf.write("## 目录\n\n")
cat_count = {}
for s in skills:
    cat_count[s["category"]] = cat_count.get(s["category"], 0) + 1
for i, c in enumerate(order, 1):
    ids = [s["id"] for s in skills if s["category"] == c]
    buf.write(f"{i}. **{c}**（{cat_count[c]} 条）：{ids[0]}–{ids[-1]}\n")
buf.write("\n---\n\n")

cur = None
for s in skills:
    if s["category"] != cur:
        cur = s["category"]
        buf.write(f"\n## {cur}\n\n")
    buf.write(f"### {s['id']}　{s['title']}\n\n")
    buf.write(f"- **场景**：{s['scene']}\n")
    buf.write(f"- **适用模型**：{', '.join(s['models'])}\n")
    if s.get("tags"):
        buf.write(f"- **标签**：{' / '.join(s['tags'])}\n")
    buf.write(f"- **画幅**：{s['params']}\n\n")
    buf.write("**提示词（可直接用）**：\n\n```text\n")
    buf.write(s["prompt"].strip() + "\n```\n\n")
    vars_ = s.get("variables") or {}
    if vars_:
        buf.write("- **可替换变量**：" + "；".join(f"{k}=`{v}`" for k, v in vars_.items()) + "\n")
    buf.write(f"- **负面提示词**：{s['negative']}\n")
    buf.write(f"- **测试素材**：{s['test_note']}\n")
    buf.write(f"- **来源**：{s['source']}\n\n")
    buf.write("---\n\n")

buf.write("\n## 通用说明\n\n")
buf.write("1. 风景改图不涉人物身份，重点是「保持地形/构图/景物位置不变」，只改光线、色调、天气或天空；换天务必让地面受光与新天空一致。\n")
buf.write("2. 风格化优先用真实参照（新海诚、吉卜力、Portra 400、国家地理），比空泛形容词稳。\n")
buf.write("3. 版式类（三宫格/冰箱贴/明信片/印章/九宫格）建议 seedream / GPT Image 2，中文排版更稳；一次只叠一种版式。\n")
buf.write("4. 负面词控制 12 词内，重点压「过饱和/过曝/贴图感/畸变/文字乱码」。\n")
buf.write("5. 版权：标注「原文」者版权归原作者，商用前确认许可或改写；实测素材用自有/授权风景图。\n")

open(out, "w", encoding="utf-8").write(buf.getvalue())
print("skills:", len(skills))
print("categories:", {c: cat_count[c] for c in order})
print("written:", out, "bytes:", len(buf.getvalue()))
