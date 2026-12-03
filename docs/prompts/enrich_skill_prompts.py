# -*- coding: utf-8 -*-
"""把所有内置技能 JSON 的 promptTemplate 逐条重写为「超详细结构化」版本。
保留每个技能原有核心意图（core）与最终 {{user_prompt}} 变量；
按 category 追加针对性的构图/光影/色彩/材质/禁止项细则。
幂等：已含【禁止项】的跳过（避免重复增强）。
运行：python docs/prompts/enrich_skill_prompts.py
"""
import json, os, glob, shutil, re

BASE = r"F:\\Harness\\APPs\\Lenscript_Flutter"
SKILLS = os.path.join(BASE, "assets", "skills")
BACKUP = os.path.join(BASE, "docs", "prompts", "skills_backup_before_enrich")

CAT = {
    "人像": {
        "composition": "以人物为视觉中心，保留原始取景与主体占比；半身/全身比例自然，不裁掉头顶与关节。",
        "light": "柔和自然光或立体轮廓光，皮肤受光均匀，保留真实阴影与高光，眼神有光。",
        "color": "肤色自然通透、不过饱和，白平衡准确，背景色彩克制不抢主体。",
        "output": "人物真实、无塑料磨皮、无换脸、无五官错位。",
    },
    "复古": {
        "composition": "保留原构图与主体占比，允许轻微暗角与边缘失光。",
        "light": "模拟胶片动态范围与轻微光晕(halation)，高光柔和溢出、暗部保留颗粒。",
        "color": "胶片色彩偏移（柯达暖调/富士青绿等），低饱和但层次丰富，黑位不死。",
        "output": "胶片质感纯正，颗粒自然，不糊不脏。",
    },
    "创意": {
        "composition": "保持主体辨识度，风格化不得破坏主体结构；背景服务于风格表达。",
        "light": "遵循该风格典型光线逻辑，整体光照统一可信。",
        "color": "配色克制统一，符合目标风格，不堆砌颜色。",
        "output": "风格纯正、细节干净、无杂乱元素。",
    },
    "合成": {
        "composition": "严格按提示指定的区域数量、比例与排列实现；对齐、留白规范，边界干净。",
        "light": "各区域光照方向与色调统一协调，拼接处无缝自然。",
        "color": "整体色调统一，区域间过渡自然。",
        "output": "版式精确、无错位、无重复主体、无不自然拼接。",
    },
    "修复": {
        "composition": "保持原图内容与构图完全不变，不新增或删除物体。",
        "light": "维持原图光向与明暗关系，不凭空改变光线。",
        "color": "色彩自然还原，不出现偏色或断阶。",
        "output": "去噪/增强清晰但不产生伪影、光晕或涂抹感。",
    },
    "电商": {
        "composition": "产品居中完整、比例真实不变形，边缘清晰；背景干净统一。",
        "light": "均匀柔和布光，高光不过曝，保留材质反射与体积感。",
        "color": "产品本色准确，无偏色，背景中性。",
        "output": "像专业商品摄影，无杂物、无变形、无虚假渲染感。",
    },
    "风景": {
        "composition": "保持地平线水平、透视自然，主体景观完整不被裁切。",
        "light": "自然光（日出/黄金时刻等），天空与地面曝光平衡。",
        "color": "自然通透，天空有层次，避免过饱和假色。",
        "output": "地貌与建筑结构真实，不添加不存在的元素。",
    },
    "风格化": {
        "composition": "保持主体轮廓与关键结构，风格化服务于整体氛围。",
        "light": "光照逻辑与该艺术风格一致，明暗关系可信。",
        "color": "遵循该风格配色体系，整体统一。",
        "output": "风格鲜明但不失主体辨识度，无杂乱笔触堆叠。",
    },
    "旅行": {
        "composition": "保留旅行场景主体与前景/背景层次，构图平衡。",
        "light": "自然明亮光线，氛围真实。",
        "color": "色彩清新自然，情绪统一。",
        "output": "场景真实、有人文气息、不造假。",
    },
    "航拍": {
        "composition": "保持俯视透视与几何秩序，主体区域完整。",
        "light": "光线均匀，阴影方向一致，不过曝。",
        "color": "色调统一，突出地貌层次。",
        "output": "透视正确、无畸变拼接痕迹。",
    },
    "街拍": {
        "composition": "保留真实街景与人文瞬间，主体位置自然。",
        "light": "环境光真实，保留现场氛围。",
        "color": "色彩有电影/纪实感但自然。",
        "output": "真实抓拍感，无摆拍痕迹、无错乱细节。",
    },
    "色彩": {
        "composition": "不改变内容与构图，仅做色彩/影调调整。",
        "light": "保留原始光比，仅优化明暗层次。",
        "color": "分级调色，肤色/天空自然，不偏色、不溢出。",
        "output": "调色高级克制，无死黑死白。",
    },
    "光影": {
        "composition": "不改变内容与构图，仅重塑光线氛围。",
        "light": "补光/氛围光自然可信，方向统一，不破坏原阴影逻辑。",
        "color": "随光影调整色温氛围，整体和谐。",
        "output": "光影自然、无脏色、无假光。",
    },
}
DEFAULT = CAT["创意"]

TEMPLATE = """你是一名资深影像编辑与艺术指导。请以专业标准完成「{title}」这一图像编辑任务。

【任务目标】
{summary}

【核心处理要求】
{core}

【主体与一致性】
严格保留原照片的主体身份、五官与面部特征、体型比例、姿势动作、服装配饰、关键物体及其相对空间位置；不得替换主体、不得增减人物、不得改变场景的核心叙事关系。若本技能属于风格化/合成/版式类，允许按创作需要重塑风格与版式，但主体辨识度与关键结构必须保留。

【构图与画幅】
{composition}
若本提示未要求改变版式，则严格保持与原图一致的宽高比例与整体构图，不裁剪、不拉伸、不扭曲主体；需要适配画幅时优先用自然扩展背景的方式。若本提示明确要求版式（如三宫格/拼贴/海报/明信片等），严格按指定区域与比例实现，各区域比例必须精确。

【光影与质感】
{light}
保留真实材质与微纹理（皮肤毛孔、发丝、布料、金属、玻璃、纸张等），避免过度磨皮、塑料感、油画感、过锐光晕与噪点堆叠。

【色彩】
{color}

【文字与水印】
除非本提示明确要求，不添加任何文字、水印、签名、边框或 Logo；若需文字，保持简洁、位置合理、拼写正确并与画面自然融合。

【禁止项】
{negative}
不出现多余手指、错位肢体、重复主体或结构错误的物体；除本提示明确要求外，不生成拼贴/多图、不改变原图内容。

【输出要求】
单张图片，高分辨率，细节干净；{output}

用户补充要求（可留空）：{{{{user_prompt}}}}"""


def core_of(prompt: str) -> str:
    p = prompt.replace("{{user_prompt}}", "").strip()
    # 去掉残留的“用户补充要求…”提示（变量已统一放到末尾）
    p = re.sub(r"用户补充(要求|说明|内容)?(（[^）]*）)?\s*[：:。]?\s*", "", p)
    p = p.strip("：: \n")
    if not p.endswith(("。", "！", "!", ".")):
        p += "。"
    return p


def enrich(d: dict) -> str:
    title = (d.get("title") or "").strip()
    summary = (d.get("summary") or "").strip()
    core = core_of(d.get("promptTemplate") or "")
    cat = (d.get("category") or "").strip()
    blk = CAT.get(cat, DEFAULT)
    neg = (d.get("negativePrompt") or "").strip()
    neg = neg.rstrip("。") + "。" if neg else ""
    return TEMPLATE.format(
        title=title,
        summary=summary,
        core=core,
        composition=blk["composition"],
        light=blk["light"],
        color=blk["color"],
        output=blk["output"],
        negative=neg,
    )


def main():
    files = sorted(glob.glob(os.path.join(SKILLS, "*.json")))
    os.makedirs(BACKUP, exist_ok=True)
    changed = 0
    skipped = 0
    for f in files:
        backup_path = os.path.join(BACKUP, os.path.basename(f))
        try:
            # 优先用备份中的“原始版”作为核心来源，保证可重复重写。
            source = backup_path if os.path.exists(backup_path) else f
            d = json.load(open(source, encoding="utf-8"))
        except Exception:
            continue
        if not isinstance(d, dict) or "id" not in d:
            continue
        if d.get("id") == "lenscript.editorial.citysea.v1":
            skipped += 1
            continue
        if "【禁止项】" in (d.get("promptTemplate") or ""):
            skipped += 1
            continue
        if not os.path.exists(backup_path):
            shutil.copy2(f, backup_path)
        d["promptTemplate"] = enrich(d)
        # 计算其它字段前需保留原字段；source 可能是备份，但 id 等一致。
        with open(f, "w", encoding="utf-8") as fh:
            json.dump(d, fh, ensure_ascii=False, indent=2)
        changed += 1
    print("enriched", changed, "skipped", skipped, "total", len(files))


if __name__ == "__main__":
    main()
