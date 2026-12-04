# Lenscript · 用语言重塑影像

**简体中文** | [English](README_EN.md)

Lenscript 是一款面向 **Android** 的 AI 影像编辑 App（Flutter 实现）。用户从手机选择照片，调用**自己配置**的 AI 图像编辑模型，通过自然语言提示词或内置 Skill 模板完成修图，并对结果进行前后对比、保存相册、分享与继续编辑。

> **定位**：给个人使用的 BYOK（Bring Your Own Key）影像工作台，不是在线 SaaS，也不内置任何厂商账号。
>
> **当前公开版本**：`v1.0.0`（`versionCode 1`，Android Debug APK，见 [Releases](https://github.com/jdt177/Lenscript/releases/latest)）。
>
> **反馈与问题**：[提交 GitHub Issue](https://github.com/jdt177/Lenscript/issues) 或发邮件 `jiangdt2000@gmail.com`。

![首页](docs/screenshots/01_home.png)

## 功能

- **AI 修图闭环**：选图 → 选技能/写提示词 → 生成 → 前后对比 → 保存到相册 / 分享 / 重新编辑。
- **94 个内置技能**：人像精修、胶片复古、日韩写真、创意风格化、构图合成、修复增强、电商封面、风景旅行等；支持收藏、搜索、多图筛选。
- **多图技能**：技能可声明 `minImages / maxImages`，例如双人合影需要 2 张、旅行九宫格需要 3–9 张、拍立得拼贴 1–9 张；不足会阻止生成并提示。
- **批量与队列**：支持多选照片批量提交、后台生成队列、队列浮标、失败详情与重试；批量页自动排除必须多图的合成技能。
- **本地优先**：原图不被覆盖，导入时复制为 App 私有工作副本；API Key 仅保存在系统安全存储，不写入 SQLite、日志或 UI 快照。
- **外观与个性化**：深色 / 浅色 / 跟随系统主题，自定义启动图标，历史记录保留期限。

<table>
<tr>
<td><img src="docs/screenshots/03_editor.png" width="260" alt="编辑页"></td>
<td><img src="docs/screenshots/04_skills.png" width="260" alt="技能库"></td>
<td><img src="docs/screenshots/06_result.png" width="260" alt="结果页"></td>
</tr>
</table>

## 支持的 AI 图像编辑协议

App 为 BYOK 客户端，在「设置 → 模型与 API → 添加配置」中选择协议并填写 `Base URL` / 模型 ID / API Key：

| 协议 | 端点 / 说明 | 常用模型 |
|---|---|---|
| OpenAI 图像编辑 | `POST {Base}/images/edits`，`Authorization: Bearer` | 按服务当前模型填写（如 `gpt-image-2`） |
| Azure OpenAI | `/openai/deployments/{部署名}/images/edits`，`api-key` 鉴权 | 填部署名 |
| 阿里云百炼 · 通义万相 | 异步 `image2image/image-synthesis` + 轮询 | `wanx2.1-imageedit` |
| 阿里云百炼 · Qwen-Image-Edit | `multimodal-generation/generation`，同步 | `qwen-image-3.0-pro` / `qwen-image-3.0` |
| 火山引擎 · 即梦 Seedream | `/api/v3/images/generations`，base64 提交 | `doubao-seededit-3-0-i2i-250628` |
| Google Gemini 图像 | `generateContent`，`inline_data` | `gemini-2.5-flash-image` |

> 适配器位于 `lib/core/providers/*_adapter.dart`；不同平台字段/尺寸支持不同，首次使用请先在 App 内「检查连接」验证，并以对应平台最新官方文档为准。

## 接入 Codex / GPT-Image（Magpie 本地网关）

Lenscript 支持通过 **Magpie** 把本机登录的 Codex/GPT-Image 能力暴露成 OpenAI 兼容接口，再接入 App。完整步骤、网络配置、排错与安全注意事项见：

**[docs/Codex接入教程.md](docs/Codex接入教程.md)**

## 环境与运行

| 组件 | 已验证版本 |
|---|---|
| Flutter | 3.50.1 stable（Dart 3.14.0） |
| JDK | 17.0.21 (Temurin) |
| Android SDK | platform android-36 / build-tools 36.0.0 / platform-tools |
| Gradle | 9.5.0（AGP 9.3.1 / Kotlin 2.4.20） |

```bash
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn

flutter pub get
flutter analyze        # 期望：No issues found!
flutter test           # 单元 + Widget 测试
flutter build apk --debug
```

产物：`build/app/outputs/flutter-apk/app-debug.apk`（包名 `com.lenscript.lenscript`，minSdk 24 / targetSdk 36）。

> 本项目在 Flutter 3.50 下开发：Material 已拆分到 `package:material_ui`，源码统一 `import 'package:material_ui/material_ui.dart';`。Windows 桌面预览需开启开发者模式（插件符号链接）；否则请使用 Android 真机/模拟器。

## 目录结构（feature-first）

```
lib/
  app/            # 主题 Token、路由、依赖容器、全局 Controller、Draft
  core/
    models/       # ProviderProfile / Skill / GenerationJob / 枚举
    providers/    # ImageEditAdapter 抽象 + 各平台适配器 + Registry
    services/     # GenerationService、队列、提示词守卫、重新编辑源解析
    storage/      # SQLite、安全存储、Provider/Skill/Settings/History 仓库
    media/        # 图片导入、预处理/多图拼合、保存相册、分享
    widgets/      # 通用按钮/卡片/空态/前后对比滑块等
  features/       # home/picker/editor/skills/generation/results/works/me/settings/shell
assets/
  skills/         # 内置原创 Skill JSON 与封面
  demo/           # AI 生成示例照片
  fonts/          # Noto Sans SC
test/             # 单元 + Widget 测试
test_screenshots/ # golden 截图测试
docs/             # 模型接入、Codex 接入、截图与交付说明
```

## 数据与隐私

- 原图不被覆盖；导入后复制为 App 私有工作副本，生成结果另存 `outputs/`。
- API Key 仅存于 `flutter_secure_storage`（设备安全存储），不进入代码仓库、SQLite、日志或 UI 快照。
- 真实请求会先提示「图片将上传至第三方服务」，由用户确认；费用由用户自己的模型账户承担。
- 不内置任何厂商账号；不提供云端中转服务。

## 免责声明与素材版权

- 本项目仅供**学习、研究和个人使用**，不提供任何商业服务或可用性保证。
- 示例照片、技能封面、图标等素材部分来自 **AI 生成**或网络公开素材，版权归原作者/权利人所有；**如有侵权，请通过 GitHub Issues 或邮箱 `jiangdt2000@gmail.com` 联系，我们会及时删除或替换**。
- 用户上传的照片、提示词和生成结果由用户自行负责；请勿用于侵犯他人肖像权、著作权、商标权或违反当地法律法规的用途。
- 本项目与 OpenAI、Azure、阿里云、火山引擎、Google 等厂商无隶属或背书关系；各平台的服务条款、计费和内容政策由用户自行遵守。

完整条款见 **[DISCLAIMER.md](DISCLAIMER.md)**，第三方素材与开源组件说明见 **[NOTICE.md](NOTICE.md)**。

## 许可

- **源码**：MIT License，见 [LICENSE](LICENSE)。
- **内置技能提示词与示例素材**：仅用于本项目展示与个人学习；第三方素材/商标权利归各自权利人，详见 [NOTICE.md](NOTICE.md)。
