# Lenscript v1.0.0 — 公开首版

> 这是一个个人使用的 Android AI 修图 App 的公开构建，**Debug APK**，不是应用商店版本。

## 下载与安装

- APK：`Lenscript-v1.0.0-debug.apk`
- SHA-256：`70960d7f8b4aa3cebff2ae7d6fe4712435ed3b3f77b71c19c391622858bb8af5`
- 大小：410,957,565 bytes（约 392 MB）
- 安装：Android 8.0+（minSdk 24）；允许“安装未知来源应用”后安装；首次使用需在 App 内自行配置模型 API。

## 本版包含

- BYOK 多协议图像编辑：Mock、OpenAI Images Edits、Azure OpenAI、阿里云百炼（万相 / Qwen-Image-Edit）、火山引擎 Seedream、Google Gemini。
- 94 个内置技能，覆盖人像、复古、创意、合成、修复、电商、风景与旅行；支持搜索、收藏与分类筛选。
- 多图技能：`minImages / maxImages` 数量声明与校验，支持双人合影、九宫格、拍立得拼贴等多图玩法。
- 批量与后台队列、失败详情、历史记录保留期限、深色/浅色/跟随系统主题、本地离线基础调整与人像美颜。
- Codex / GPT-Image 可通过 Magpie 本地网关接入，详见 [Codex 接入教程](Codex接入教程.md)。

## 重要说明

- 本项目仅供学习、研究和个人使用，不提供商业服务或可用性保证。
- 示例照片/技能封面等素材部分来自 AI 生成或网络公开素材，如有侵权请联系 `jiangdt2000@gmail.com` 或提交 GitHub Issue，我们会及时下架/替换；详见 [DISCLAIMER.md](../DISCLAIMER.md)。
- 模型调用费用与合规由用户和服务商承担；请使用自己的 API Key，不要提交密钥或私人照片。
- 本项目与 OpenAI、Azure、阿里云、火山引擎、Google 等厂商无隶属或背书关系。

## 验证

- `flutter analyze`：No issues found
- `flutter test`：60 项全部通过
- Android Debug 构建：`versionName 1.0.0 / versionCode 1`
