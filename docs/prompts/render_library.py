# -*- coding: utf-8 -*-
import json, io, sys

src = r"F:\Harness\APPs\Lenscript_Flutter\docs\prompts\prompt_library_v2.json"
out = r"F:\Harness\APPs\Lenscript_Flutter\docs\prompts\提示词库_v2.md"

d = json.load(open(src, encoding="utf-8"))
skills = d["skills"]
meta = d["meta"]

order = []
for s in skills:
    if s["category"] not in order:
        order.append(s["category"])

buf = io.StringIO()
buf.write("# Lenscript 提示词库 v2（50 条 · 完整精确版）\n\n")
buf.write(f"> 版本：{meta['version']}　日期：{meta['date']}　模型：{', '.join(meta['models'])}\n")
buf.write("> 每条给出**完整可直接用的提示词**；`【】`/变量表为可替换项；`负面` 为追加的负面提示词；`画幅` 为建议尺寸；`测试素材` 为后续实测建议。\n")
buf.write("> 结构化版本：`prompt_library_v2.json`（可直接导入 Lenscript 技能库）。\n\n")

# TOC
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
buf.write("1. 改图第一句先写「保持身份/五官/姿势/服装/构图不变」，再写改什么；一次只改一个变量。\n")
buf.write("2. 用真实参照名（胶片型号、摄影师、品牌）替代空泛形容词；要出字用「」把字括起来并说明位置。\n")
buf.write("3. 负面词控制在 12 词内，避免写具体部位；部位崩就裁切/遮挡/局部重绘。\n")
buf.write("4. 模型差异：GPT Image 2 中文渲染强、长描述理解好；Nano Banana Pro 画质高、改图人物不走样；Seedream 中文审美好人像国风自然。\n")
buf.write("5. 版权：标注「原文」的提示词版权归原作者，商用前请确认许可或改写；实测素材请替换为自有/授权图片。\n")

open(out, "w", encoding="utf-8").write(buf.getvalue())
print("skills:", len(skills))
print("categories:", {c: cat_count[c] for c in order})
print("written:", out, "bytes:", len(buf.getvalue()))
