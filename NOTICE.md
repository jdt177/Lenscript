# 第三方素材与开源组件说明 / Third-party Assets & Open-source Notice

## 素材与提示词

- `assets/demo/` 中的示例照片为 **AI 生成**（使用本机配置的 `codex/gpt-image-2`），人物为虚构形象，不对应真实人物。
- `assets/skills/covers/` 中的技能封面为 **AI 生成**或基于 AI 合成人物/物体制作，仅用于技能展示。
- `assets/skills/*.json` 中的内置技能提示词由本项目整理、改写或原创；部分版式/风格灵感来自公开分享的提示词与开源 Skill，例如：
  - `v2x_gathered_scenes_zine.json`：参考 Zeejay0 的 `scenes-gathered-zine-v1-3`（见 `docs/内置技能清单_v2.md` 的记录）。
  - `v2x_minimal_zine_poster.json`：参考 `gc-minimal-zine-poster-v0-3`。
  - 其余提示词参考公开的摄影、设计与 AI 修图教程进行整理和润色。
- 若权利人认为上述素材或提示词使用不当，请按 [DISCLAIMER.md](DISCLAIMER.md) 中的联系方式提出，我们会及时处理。

## 字体

- `assets/fonts/NotoSansSC-Regular.ttf`：Noto Sans SC，SIL Open Font License 1.1（OFL-1.1）。版权归 Google / Adobe 及字体贡献者所有。

## 主要开源依赖

本项目使用 Flutter 生态的开源包，主要包括：

- `flutter` / `material_ui`（BSD-3-Clause）
- `go_router`（BSD-3-Clause）
- `dio`（MIT）
- `image_picker`（BSD-3-Clause）
- `path_provider`、`shared_preferences`、`sqflite`、`flutter_secure_storage`（各自 MIT/BSD 类许可）
- `image`（MIT）
- `share_plus`、`gal`（BSD-3-Clause / MIT 等，详见包内 LICENSE）
- `exif`（MIT）

完整依赖与版本以 `pubspec.yaml` / `pubspec.lock` 为准。各依赖的版权与许可归其原作者所有；使用或分发时请遵守对应 LICENSE。

## 商标

OpenAI、ChatGPT、Azure、阿里云、通义、火山引擎、Seedream、Google、Gemini 等名称与标识为其各自权利人的商标或注册商标。本项目仅作技术说明与互操作性演示，不构成任何形式的关联、赞助或背书。
