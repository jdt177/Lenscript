# Lenscript — Android AI 修图 App 建设方案

> **文档版本：** v1.0（交付开发 Agent 的实施基线）  
> **更新日期：** 2026-11-23  
> **项目名称：** Lenscript  
> **技术路线：** Flutter + Dart，**Android 优先**  
> **视觉基调：** 方案 A — 曜石暗色（Obsidian），品牌暖金色  
> **核心口号：** 用语言重塑影像  
> **开发前提：** 用户电脑上 **Flutter 已安装**。Agent 应先核验现有环境，不要重复安装或重置 Flutter。

## 0. 给开发 Agent 的执行指令（先读）

你的任务是将本方案转化为 **真实可运行的 Flutter Android 应用**，而不是网页演示、静态截图或只有空壳的 UI。采用渐进交付，先实现完整的单图 AI 修图闭环，再扩展高级功能。

1. 在现有电脑上执行 `flutter --version`、`dart --version`、`flutter doctor -v`、`flutter devices`，记录信息；**不要擅自重装 Flutter、Android SDK 或修改全局开发环境**。
2. 如项目目录不存在，在用户指定位置创建 `lenscript` Flutter 工程；如已存在，先检查并复用，避免覆盖已有工作。应用显示名 **Lenscript**，包名 / applicationId 需在创建工程时与用户现有项目约定一致，不要把示例包名直接用于发布。
3. 使用 **Flutter 原生 Widget** 重建本文件 `assets/` 内的设计图。设计图仅是视觉与交互参考，图里的旧标题“AI 修图 App”全部替换为 **Lenscript**；图中展示的模型名称只是占位，不等于已经实现支持。
4. **先以 Mock 模型实现完整 UI 流程**，之后引入实际 API 适配器；UI 不得依赖一个特定模型平台。
5. API Key、Base URL、模型与高级推理参数属于 **设置**，不作为首页和修图页的主要展示内容；修图页仅展示简短的“引擎状态 / 当前配置”入口，避免打扰主流程。
6. 不要未经用户同意擅自上传图片到任何第三方服务器；首次真实请求前必须明确提示图片将发送至用户选择的 API 服务商。
7. 完成每个里程碑后运行 `flutter analyze` 和相关测试，并交付页面截图、已完成项、未完成项、运行指令及已知问题。**不得把 Mock 生成效果说成真实模型输出。**
8. 遇到 API 协议、许可证、权限或模型能力不确定时，优先做可替换接口和保守降级，不要猜测或硬编码；记录问题及解决方案。

**本版决策：** Flutter 已安装、安卓优先、暗色专业摄影风格、用户自由配置 API/模型/提示词、内置技能与提示词库、照片本地导入与保存。其他如云端账号、商业订阅、视频、复杂局部蒙版等均不属于首发版必做。

---

## 1. 产品定位与目标

### 1.1 一句话描述

**Lenscript 是一款面向 Android 的 AI 影像编辑工具：用户从手机选择照片，调用自己配置的 AI 图像编辑模型，通过自然语言或预设 Skill 完成修图，并对结果进行对比、保存与复用。**

### 1.2 产品特征

- **照片是主角：** 首页以摄影作品、快捷修图入口和精选技能为核心，不设计成 AI 聊天应用。
- **BYOK / 自带模型：** 用户可配置服务端地址、凭证、模型与参数；应用不内置共享密钥。
- **Prompt + Skill 双入口：** 自由输入提示词或使用可编辑的 Skill 模板，两种路径可组合。
- **专业暗色 UI：** 曜石黑、深灰卡片、暖金主按钮，突出图片内容与前后对比。
- **隐私与透明：** 本地保存作品与历史，远程调用前告知数据流向；原图不覆盖。
- **低门槛与可扩展：** 首版完成单图闭环；批量处理、局部重绘、模板社区等采用扩展架构，不要求首版实现。

### 1.3 用户使用场景

| 场景 | 用户动作 | 预期结果 | 首版 |
|---|---|---|---|
| 日常照片优化 | 选一张照片 → 选择“画质增强”Skill → 生成 | 图像增强并可保存 | P0 |
| 自定义效果 | 选图 → 输入“调整为暖色黄昏氛围，保持人物不变” | 依据提示词生成修图 | P0 |
| 人像自然修饰 | 选图 → 人像 Skill → 修改提示词 | 自然修饰且尽量保持主体 | P0 |
| 自建模型调用 | 设置 API 地址、密钥、模型 ID → 验证 → 修图 | 可通过兼容适配器请求 | P0：至少一种真实协议 |
| 复用修图方法 | 收藏 / 修改 / 新建 Skill | 快速重复应用效果 | P0：本地版 |
| 多图统一风格 | 选择多张图片并批处理 | 多个独立输出任务 | P1 |
| 精细局部修改 | 圈选/蒙版 → 指定区域改动 | 仅目标区域重绘 | P2，视模型能力 |

### 1.4 暂不实现

暂不要求登录、社交动态、订阅支付、云端项目同步、素材商店、AI 聊天入口、视频编辑、相机遥控、RAW 完整工作流、任意图片模型自动兼容、复杂 PS 图层系统。未来需要时另立需求，不允许 Agent 因截图中的推荐卡片而自行扩大范围。

---

## 2. UI 设计基准与参考图

### 2.1 核心设计图（必须参考）

**图 A — 暗色视觉规范 + 首页 / 图片选择 / 修图工作台。** 这是选定的主视觉基准，优先级最高。

![Lenscript 曜石暗色视觉规范与核心页面](assets/ui-dark-core-hires.png)

**图 B — 完整修图流程、技能库、提示词编辑、模型选择与设置的补充参考。** 此图用于补齐信息架构；如果细节与图 A 不一致，以图 A 的黑金色彩和控件风格为准。

![Lenscript 完整设计流程补充参考](assets/ui-dark-full-flow-hires.png)

**图 C — 来自用户最初提供的参考 App 截图汇总。** 仅借鉴交互思路，如相册、工具卡片、相机传图/预设库等；**不是要求照搬 UI 或实现相机联机功能**。

![初始参考案例整理](assets/inspiration-original-references.jpg)

### 2.2 单页面参考图

| 页面 | 高保真截图参考 | 需要提炼的核心元素 |
|---|---|---|
| 首页 | ![首页](assets/screen-home.jpg) | 顶部品牌、摄影图、突出“开始修图”、快捷入口、精选技能、最近作品 |
| 选择图片 | ![图片选择](assets/screen-photo-picker.jpg) | 深色三列网格、选中状态、底部数量与下一步操作 |
| 修图工作台 | ![修图工作台](assets/screen-editor.jpg) | 大图预览、常用 Skill、提示词编辑框、固定生成按钮 |
| 灵感 / Skill 库 | ![Skill 库](assets/screen-skills.jpg) | 分类 Tabs、图文卡片、搜索、应用模板、收藏入口 |
| 提示词编辑 | ![提示词](assets/screen-prompt.jpg) | 自定义多行输入、常用短语、保存为 Skill |
| 结果对比 | ![结果页](assets/screen-result.jpg) | 原图与效果、对比滑块、保存、再编辑、分享 |
| 模型配置参考 | ![模型](assets/screen-model-reference.jpg) | **仅作为设置子页参考**，非日常前台入口 |
| 设置页 | ![设置](assets/screen-settings.jpg) | 模型 / API、生成偏好、存储、关于 |

> **注意：** 参考图中的人像/风景均为视觉占位素材。真实 App 应加载用户选择的图像，不能依赖截图裁切出的图片作为实际图像编辑内容。设计稿并非像素级交互规范，Agent 需按 Flutter 自适应布局实现；不要因设计图文字、图标或模型示意而做功能假设。

### 2.3 视觉 Token（统一使用）

完整机器可读文件：[`examples/design_tokens.json`](examples/design_tokens.json)。Flutter 内应实现 `AppColors`、`AppTypography`、`AppSpacing`、`AppRadius` 等集中常量，禁止全项目散落魔法数。

| 类型 | 建议取值 | 用途 |
|---|---|---|
| App 背景 | `#0B0B0C` | 首页 / 编辑器 / 各页黑底 |
| 一级卡片 | `#1A1A1D` | 功能卡、信息卡、配置项 |
| 浮层卡片 | `#242428` | 输入框、Bottom Sheet |
| 分割线 | `#323237` | 低对比边界 |
| 主强调金 | `#F8D24B` | 主 CTA、选中态、关键 Icon |
| 主按钮文字 | `#101011` | 金色按钮上的深色文字 |
| 主文字 | `#F5F5F6` | 标题与正文 |
| 次文字 | `#AAAAB2` | 描述、次要状态 |
| 辅助蓝 | `#7CA6FF` | 非主要功能状态，少量使用 |
| 成功 / 错误 | `#66C48F` / `#FF746A` | 上传 / 保存结果与失败 |
| 布局基准 | 8dp 间距体系，左右安全留白约 20dp | 统一节奏 |
| 卡片圆角 | 12–16dp；大图 16–20dp | 专业、柔和但不过度圆润 |
| 主 CTA | 高度 52–56dp，最小点击区 48×48dp | 易点击 |
| 字体 | Android 系统 sans-serif；中文可适配 Noto Sans SC / 思源黑体 | 不强制捆绑第三方字体；**不使用 Arial** |

**排版建议：** 顶部主标题约 22–24sp；分区标题 17–18sp；正文 14–16sp；辅助信息 12–13sp。考虑文字缩放、系统导航栏安全区域、不同分辨率、无障碍语义标签。

### 2.4 组件与交互语言

- 金色只用于“开始修图”“开始生成”“保存”及少量选中态；不要让所有图标都变金色。
- 图像始终保留原比例，使用 `BoxFit.contain` 或适合的可裁切预览策略，不能默默修改原图比例。
- 深色卡片优先，避免过多渐变、玻璃拟态、重投影和促销 Banner。
- 主按钮可轻微按压反馈；输入框聚焦、卡片选中、生成加载和错误状态需有明确反馈。
- 视觉上的“技能”和“滤镜”不能混淆：Skill 是可执行的提示词 / 参数模板，不是本地实时滤镜；如果需要实时预览，必须有真实本地算法或明确写“效果示意”。
- 优先 Material 3 控件与 Flutter 自定义 Theme，底部导航遵循系统手势安全区，不写死屏幕像素。

---

## 3. 信息架构与路由

```mermaid
flowchart TD
  A[启动 Lenscript] --> H[首页 /home]
  H --> P[系统照片选择 /pick]
  H --> S[灵感技能库 /skills]
  H --> W[我的作品 /works]
  H --> ME[我的 /me]
  P --> E[修图工作台 /editor]
  S --> E
  E --> PR[提示词编辑 /prompt]
  E --> G[生成任务与进度 /generation]
  G --> R[结果与前后对比 /result/:id]
  R --> E
  ME --> C[设置 /settings]
  C --> API[模型与 API /settings/providers]
  C --> PREF[生成偏好 /settings/preferences]
  C --> STORAGE[存储隐私 /settings/storage]
  C --> ABOUT[关于 /settings/about]
  W --> R
```

**底部主导航建议：** `首页` / `技能` / `作品` / `我的`。首页的大金色按钮直达系统选图流程；相册选择是一个操作步骤，不强制做成常驻 Tab。这样比参考图中的“首页 / 图库 / 技能 / 我的”更符合“修图 → 产出 → 复用”的闭环。若要严格保留“图库”Tab，可在完成 P0 后再讨论，不要并行实现两个相册体系。

**跨页面草稿状态：** 进入 Skill 库再返回、编辑提示词、从结果页重新编辑时，应保留原图、选中 Skill、提示词及模型快照；关闭草稿需提示是否放弃未生成编辑。

---

## 4. 主要页面与交互细则

### 4.1 首页 `/home`

**内容结构（从上到下）：** 品牌 Lenscript + 简短口号 → 横向摄影主视觉卡 → **开始修图** 金色 CTA → 快捷入口（技能、我的预设、批量处理后续）→ 最近修图横向图列 → 精选 Skill → 底部导航。

- 初次使用：显示“选择一张照片开始修图”，不要出现假的历史作品；精选卡可用 App 自带已授权的示例图。
- 未配置 API：仍能浏览 UI、选择图片、编写提示词与看示例；点击真实生成时清晰引导至设置。
- 首页不应默认展示 Key、Base URL、完整模型列表；仅通过“我的 → 设置”管理。
- MVP 不做社区 Feed、会员广告条、用户注册弹窗。

### 4.2 选择图片 `/pick`

- **P0 首选 Android 系统照片选择器（Android Photo Picker）。** 允许用户选取 1 张照片；导入成功后将读取到的 URI 内容复制为 App 私有的工作副本，避免临时访问授权丢失。保留原图独立不变。
- 图 A 中的三列网格是一种视觉愿景。首版可设计内部“最近导入 / 本地草稿”三列网格，真正浏览手机全部相册通过系统选择器完成。
- 支持常见 JPG / PNG / WebP（按解码能力）；显示文件尺寸、分辨率、格式，超限需提示。HEIC/RAW 等列为待验证格式，不应默认为可用。
- 图片可能具有 EXIF 旋转、超大像素、广色域、损坏或 URI 无法访问，均需处理 / 提示。
- P1 可扩展多选及独立图库网格；如需直接列举相册资产，必须另行评估 `photo_manager`、Android 14+ 受限授权和 Google Play 媒体权限政策。
- 首版不应请求无必要的全量相册读取权限。

### 4.3 AI 修图工作台 `/editor`

**页面布局（上到下）：** 顶部返回及页面标题 → 大幅原图预览（支持缩放、平移）→ 常用 Skill 横向滑动条 → 当前应用 Skill 提示 / “自定义” → 多行提示词输入 → 低调的模型状态入口 → **开始生成** 金色固定按钮。

**交互要点：**

1. 选择 Skill 后将可编辑的模板展开到提示词区域；用户可以继续修改，不被固定预设锁死。
2. 提示词必须可完全自定义、复制、粘贴、清空、撤销草稿；保存时保留完整文本而非只保存 Skill 名称。
3. Skill 与用户补充要求的组合规则要可见。例如先呈现模板，再在“补充要求”输入，用户可展开“最终发送的提示词”进行检查。
4. 默认使用“设置”中选定的 Provider / Model。工作台仅用一行“当前引擎：已配置 / 未配置”展示状态，允许点击去设置，不展开 API Key 或高级参数。
5. 在开始生成前校验：原图可读取、提示词有效、Provider 已配置、模型确实支持 **图像输入 + 图像编辑 / 图像输出**，并在发送前提示远程上传。
6. 防止快速连点重复收费；同一个生成请求有唯一 `jobId`。设备旋转、前后台切换、页面重建不得无意重复提交任务。
7. “生成中”只能显示真实已知的进度阶段，例如“准备图片 / 上传中 / 等待模型 / 保存结果”，**不得伪造百分比或剩余秒数**。

**首版约束：** 一次只编辑一张图。批量模式和局部蒙版不作为首版假按钮。图中若出现批量/局部功能入口，首版可隐藏或标注“后续支持”。

### 4.4 灵感 / Skill 库 `/skills`

- 分类建议：`全部`、`人像`、`风景`、`色彩`、`光影`、`修复`、`创意`。
- 卡片：封面示意图、中文标题、1 行效果简介、标签、收藏按钮、“使用”入口。
- 筛选与搜索支持标题 / 标签 / 说明；可查看 Skill 详情、编辑副本、收藏、从现有提示词创建自定义 Skill。
- 内置内容采用 **离线随 App 发布的有版权或许可依据的精选模板**；不要在运行时随意抓取网上提示词、仓库或代码。
- 每个外部引用模板要记录 `sourceUrl`、作者、许可证、版本，必要时在详情页显示来源；内容不明或许可不明时不内置，先使用原创示例。
- Skill 是**声明式数据（JSON）**，不具备任意脚本执行能力；不得允许通过远程 Skill 执行 shell、Dart、JS 或修改用户设备文件。

### 4.5 提示词编辑 `/prompt`

- 多行输入，提供清晰度 / 自然肤色 / 光影层次 / 构图保护等可点选词组；不强制输入长度为设计图中示意值（按模型限制动态提示）。
- 提供“恢复该 Skill 默认文本”“另存为我的 Skill”“复制提示词”。
- 支持用户变量 `{{user_prompt}}` 等，显示最终组合后的可读提示词，不做不透明拼接。
- 如模型不支持独立 `negativePrompt`，适配器应按该模型支持的形式合并或说明忽略，不能盲目传不受支持的字段。

### 4.6 生成中 `/generation`

- 生成任务状态：`draft → queued → preprocessing → submitting → waiting → succeeded / failed / cancelled`。
- 允许用户离开进度页查看作品列表；前台运行请求可继续，后台长任务的可靠性依赖 Android 生命周期，应按阶段评估是否需要合规的后台机制。
- 用户取消：应立即停止本地重试和 UI 等待；远程服务若已受理，**取消不代表服务商取消计费**，要在 UI 中明确。
- 错误页展示人类可读错误、重试按钮、脱敏技术详情（HTTP 状态/请求标识）；禁止向 UI 或日志泄露 Key。

### 4.7 结果对比 `/result/:id`

- 默认显示原图 / AI 修图后：支持中轴拖动式 Before–After 对比，也可切换单图查看；图片完整显示且遵循正确宽高比。
- 操作：`保存到相册`、`重新编辑`、`复制提示词`、`分享`、`删除该结果`。保存路径和文件名由系统媒体接口安全处理。
- 原图不可修改 / 覆盖；每次生成新建结果文件及历史记录。
- 结果详情保存：输入照片引用、输出文件路径、Skill ID / 版本、最终提示词、模型配置 ID / 模型名、时间、状态、可读错误信息；**不保存或显示 API Key**。
- 连续编辑时以上一个结果作为下一次输入，形成明确的版本链；允许返回最初原图。

### 4.8 我的作品 `/works`

- 展示本地修图历史：缩略图、时间、Skill 名、成功/失败状态；按时间倒序，可搜索和删除。
- 点开历史恢复结果页；对历史作品选择“再次修图”会开启**新任务**，而非覆盖之前的作品。
- 没有历史时展示精致的空态和“开始修图”入口，不使用伪造的成果图片。

### 4.9 我的 / 设置 `/me`、`/settings`

**我的**：作品数、我的收藏 Skill、我的自定义 Skill、设置、关于。首版无需用户登录。

**设置**（低调、专业）：

1. **模型与 API（核心）**：添加 / 编辑 / 删除 Provider 配置，设定当前默认配置；字段为展示名、协议类型、Base URL、API Key、模型 ID、必要的请求选项；提供“检查连接”和“测试图像编辑（可能产生费用）”两个分开的操作。
2. **生成偏好**：图像质量、输出格式（依据模型支持）、超时、最大上传尺寸、并发上限等；仅展示当前协议真正支持的参数，避免随意传参。
3. **存储与隐私**：清理工作副本 / 缓存、历史保留策略、图片上传说明、隐私声明、导出/删除本地配置。
4. **关于**：App 版本、开源许可、反馈入口。

**关于模型列表的关键限制：** 图片里的模型名称和图标仅为排版示例。不同厂商图像接口不完全兼容；不允许简单让用户填写任意聊天模型 ID 就宣称其能修图。必须通过能力字段与真实协议适配器判断。

---

## 5. AI 请求与模型适配设计（重要）

### 5.1 架构原则

用户自己配置 API，但不同服务的“图生图 / 编辑”请求格式、图片上传方式、响应解析方式并不统一。**“OpenAI 兼容”通常不等于“图像编辑能力兼容”。** 禁止在 Flutter 页面层拼接请求 JSON / URL。

```mermaid
flowchart LR
  UI[Flutter Editor UI] --> VM[EditorController]
  VM --> JOB[GenerationService]
  JOB --> IMG[ImagePreprocessor]
  JOB --> REG[ProviderRegistry]
  REG --> A[ImageEditAdapter A]
  REG --> B[ImageEditAdapter B]
  REG --> M[MockAdapter]
  A --> REMOTE[用户配置的远程服务]
  B --> REMOTE
  JOB --> STORE[Local Storage + History]
  STORE --> UI
```

**接口建议（伪 Dart，不强制代码逐字照抄）：**

```dart
abstract interface class ImageEditAdapter {
  String get protocolId;
  Future<ConnectionTestResult> checkConnection(ProviderProfile profile);
  Future<EditResult> editImage(
    EditRequest request, {
    required ProviderProfile profile,
    required CancelToken cancelToken,
  });
}

class EditRequest {
  final String jobId;
  final String inputImagePath;
  final String resolvedPrompt;
  final String modelId;
  final Map<String, Object?> supportedOptions;
  // 注意：原始 API Key 不属于 Request，也不能写入持久化任务日志
}
```

### 5.2 协议与优先级

| 优先级 | 适配器 | 说明 |
|---|---|---|
| P0 必须 | `MockImageEditAdapter` | 无网络情况下保证 UI 和历史链路可演示；结果需明确标注 Mock |
| P0 必须 | **一种真实可用的图片编辑 API 适配器** | 优先用户实际持有的服务；需明确该服务支持输入图片和返回图片，完成端到端真机验证 |
| P1 可选 | OpenAI Images 编辑类协议 | 与当前真实文档核对 multipart 参数、鉴权、返回形式；不能假定所有兼容站都支持 |
| P1 可选 | Gemini 原生多模态图片协议 | 按厂商当前接口实现，不能用 Chat Completions 参数套用 |
| P1 可选 | 第三方 OpenAI-compatible / 自建网关 | 仅在该网关 **明确提供具体图像编辑实现** 时增加对应 adapter |

**用户配置类型示例：**

```text
ProviderProfile
 ├── id: uuid
 ├── displayName: string
 ├── protocolType: enum (由应用已实现的适配器决定)
 ├── baseUrl: HTTPS URL
 ├── modelId: string
 ├── credentialReference: secureStorageKey
 ├── capabilities: [imageInput, imageOutput, imageEdit, mask?, referenceImage?]
 ├── settings: {timeoutSeconds?, outputFormat?, quality?, size? ...}
 └── enabled/default: boolean
```

**关键约束：**

- API Key 只放加密安全存储（Android Keystore 支持的机制），数据库仅保存密钥引用，不把密钥放入 SQLite、普通 SharedPreferences、示例工程或 Git 仓库。
- 所有生产请求优先仅允许 `https://`；本地调试 HTTP 需明示仅限开发场景，不默认允许任意明文上行。
- URL 做合法性与端点范围验证；若允许自定义主机，发送前清楚显示将访问的域名，注意用户照片及提示词数据会传出设备。
- 连接检查只证明认证 / 链路部分可用，**不代表图像编辑已通过**。真正的最小图像编辑测试应明确提醒可能产生 API 费用，并由用户主动触发。
- 支持返回 `image bytes` / `base64` / `result URL` 的按协议解析；下载远程 URL 时限制目标与跳转、超时、文件大小、MIME 等，避免任意 URL 下载导致风险。
- 上传前验证图片类型、大小和目标能力；必要的压缩/尺寸调整仅在工作副本上进行；不改变本地原图，尽可能剔除不必上传的定位元数据。
- 区分 HTTP 401/403、404/不支持协议、413/文件过大、429/限流、5xx、网络断开、超时、响应格式错误、空结果。可重试错误使用指数退避；**对可能已收费的生成请求不要默认自动重放**。
- 任何参数（例如 `negativePrompt`、`seed`、`imageSize`）都应经过模型能力约束；不支持时隐藏、转换或报可理解错误。

### 5.3 生成任务与状态快照

```text
GenerationJob
  jobId, createdAt, updatedAt, status
  sourceLocalPath, sourceAssetReference?, resultLocalPath?
  selectedSkillId?, selectedSkillVersion?
  originalPrompt, resolvedPrompt, negativePrompt?
  providerProfileId, adapterProtocol, modelId, supportedOptionsSnapshot
  requestStartedAt?, requestFinishedAt?, sanitizedErrorCode?, sanitizedMessage?
  parentJobId?    # 从某次结果继续编辑时引用上一版本
```

在点击生成的一刻冻结 `resolvedPrompt`、`modelId` 和有效参数。即使用户之后改设置或 Skill，也不能改变已经提交的任务内容。

---

## 6. Skill / Prompt 模板机制

### 6.1 最小 Skill 结构

示例文件：[`examples/skill_example.json`](examples/skill_example.json)。正式内容根据运行时 schema 校验。

```json
{
  "id": "lenscript.landscape.cinematic.v1",
  "version": "1.0.0",
  "title": "电影感风景",
  "category": "风景",
  "summary": "增强画面层次与光影氛围",
  "source": {"type": "original", "author": "Lenscript", "license": "原创", "url": null},
  "promptTemplate": "请将照片调整为自然的电影感光影，控制高光，提升层次；保留原始地形和构图。用户补充：{{user_prompt}}",
  "negativePrompt": "避免不真实的天空和凭空增加建筑",
  "variables": [{"key": "user_prompt", "type": "text", "default": ""}],
  "requires": ["image_input", "image_output", "editing"],
  "tags": ["电影感", "风景", "光影"]
}
```

### 6.2 组织方式

```text
assets/skills/                # 首发精选、离线只读 JSON
lib/features/skills/          # 展示 / 收藏 / 搜索 / 预设编辑
local_db/custom_skills        # 用户自己创建与复制的 Skill
```

**Skill 解析流程：** 读取模板 → 校验 schema 与兼容能力 → 填充变量 → 产生可预览的最终提示词 → 用户确认/继续修改 → 生成任务保存快照。Skill 元数据必须有稳定 ID 和版本，不能因为文本改变使历史记录含义丢失。

**首发建议至少 6 项原创模板：** 画质增强、人像自然优化、胶片色彩、风景层次增强、夜景降噪、暖色氛围。模板仅表达用户意图；结果由实际模型能力决定，不宣称每个模型都能稳定保留人物面部或精确修改局部。

### 6.3 公开网络模板的使用原则

优先选择许可证清晰的公开提示词，保存作者、链接和许可；对不允许再发布的内容只提供外部链接或自行原创改写的功能说明。不要混入未经核实的网络 prompt、下载并执行未知 Skill、动态安装脚本、远程插件执行。首版可以仅包含原创 Skill，后续再维护 curated 资源清单。

---

## 7. Flutter 技术架构建议

### 7.1 技术选择

| 领域 | 推荐方案 | 说明 |
|---|---|---|
| UI | Flutter Material 3 + 自定义 Dark Theme | 原生 Android 体验；视觉由 Token 控制 |
| 开发语言 | Dart | 已安装 Flutter，直接复用现有工具链 |
| 状态管理 | Riverpod 或 Flutter 官方推荐的 MVVM 方案 | 二选一并在项目中保持统一；推荐 Riverpod 处理依赖注入与异步状态 |
| 路由 | `go_router` | 统一 deep link、嵌套导航、参数化结果页 |
| 网络 | `dio` | 请求、上传进度、取消、超时、拦截器（**日志必须脱敏**） |
| 图片导入 | `image_picker` + Android Photo Picker | 首版低权限选图，适合单图修图 |
| 图片处理 | `image` 等，经真机性能验证 | 缩放、格式转换、EXIF 方向；大图须防 OOM |
| 本地数据库 | SQLite（`drift` / `sqflite`） | 保存历史、Skill、配置元信息 |
| 敏感存储 | `flutter_secure_storage` | 保存 API Key / 自定义敏感 Header |
| 文件 / 缓存 | `path_provider` + 原生 MediaStore 接口或经验证的插件 | 工作副本、缓存、导出相册，符合 Android 分区存储 |
| 分享 | `share_plus`（如兼容） | 调用系统分享面板 |
| 测试 | `flutter_test`、Widget / integration tests | MockAdapter 必须支持 UI 测试 |

**依赖安装：** 使用当前 Flutter / Dart SDK 支持的稳定版本；由 Agent 查询 `pub.dev` 兼容性后固定 `pubspec.lock`，不要根据本文件随意写死插件版本。若某插件与本地 Android SDK 冲突，以最小改动解决，并记录原因。

### 7.2 推荐目录（feature-first）

```text
lenscript/
├── android/
├── assets/
│   ├── icons/
│   ├── illustrations/
│   ├── demo/                  # 自有/可授权的示例图片
│   └── skills/                # 本地 JSON 技能库
├── lib/
│   ├── main.dart
│   ├── app/
│   │   ├── app.dart
│   │   ├── router.dart
│   │   └── theme/             # 颜色、字号、间距、控件 Theme
│   ├── core/
│   │   ├── networking/        # dio client，安全请求与错误映射
│   │   ├── providers/         # 图像编辑协议 Adapter + Registry
│   │   ├── media/             # URI 导入、图片处理、MediaStore 保存
│   │   ├── storage/           # 数据库、安全存储、文件管理
│   │   ├── models/            # 跨模块类型与协议
│   │   └── widgets/           # 通用按钮、卡片、空态、状态提示
│   └── features/
│       ├── home/
│       ├── picker/
│       ├── editor/
│       ├── skills/
│       ├── generation/
│       ├── results/
│       ├── works/
│       └── settings/
├── test/
│   ├── unit/
│   ├── widget/
│   └── fixtures/
├── integration_test/
└── README.md
```

**模块责任边界：** UI 只处理展示和用户交互；Controller / ViewModel 管理状态；Repository 读写本地数据；`GenerationService` 调用 `ImageEditAdapter`；Adapter 负责厂商协议。设置模块不能直接持有编辑器 Widget 的状态，换模型后通过依赖注入传递选中配置。

### 7.3 本地数据模型（首发）

`ProviderProfile`（普通元数据，不含明文 Key）、`Skill`、`FavoriteSkill`、`GenerationJob`、`GeneratedAsset`、`AppPreference`。保存兼容的 schemaVersion，升级时通过 migration 维护历史。不允许通过“清空缓存”按钮删除用户保存的正式作品；缓存和作品必须隔离。

### 7.4 图片和文件处理策略

- 相册选图 URI 可能只提供临时访问权，导入时复制到 App 私有 `input/` 工作目录并生成缩略图；做好复制失败 / 权限变化处理。
- 本地采用原始像素或经用户允许的高质量工作副本；仅预览加载缩略图/分辨率适配版，不在主线程一次性解码多个高分辨率大图。
- API 可能有文件大小、像素、格式、数量限制，数据预处理由 Adapter 决策，必要时明确告诉用户上传的是压缩副本。
- 生成结果保存于 App 私有 `outputs/`，点击“保存到相册”时通过 MediaStore 写入用户媒体库；分享时通过安全的内容 URI / 系统分享通道。
- 避免每次启动自动扫描全部相册；缩略图和历史采用懒加载、列表虚拟化。

---

## 8. 隐私、安全、权限与错误处理

### 8.1 用户可理解的隐私说明

首次真实调用前，在可关闭但需主动确认的提示中表明：**“本次修图会将选中的图片和提示词发送到你配置的第三方 API 服务，服务方可能按其协议处理和计费；Lenscript 不负责该服务的数据保留政策。”** 保存确认的服务域名 / 协议版本；服务域名变更时重新提示。

### 8.2 最小权限与系统规范

- **优先 Android Photo Picker**，按需获得用户选择图片的访问权，避免无必要请求整库照片权限。仅在未来真正实现独立图库且满足权限政策时引入额外相册读取授权。
- 图像导出优先 MediaStore / 系统机制，不以“需要存储权限”作为默认理由申请过宽权限。
- 不要求相机、通讯录、定位、麦克风权限；若未来加入拍照功能再申请相机权限。
- 禁止在日志、崩溃报告、分析事件或分享截图中输出 API Key / 授权 Header / base64 原图。debug 日志默认脱敏，release 禁止敏感网络内容日志。
- 不在 APK 中写入真实 API Key；禁用对密钥不受控的明文备份，必要时调整 Android Backup 策略。

### 8.3 安全与异常清单

- 断网、403、429、5xx、TLS 失败、HTTPS 证书错误。
- 模型不支持图像编辑、返回文本不返回图片、文件超过限制、响应空图片、图片格式无法解码。
- 设备存储不足、运行中被 Android 回收、任务已提交但返回超时、不小心重复点击。
- 用户删除选中原图、选图 URI 权限失效、历史输出文件被用户删除、字体缩放 / 横竖屏布局变化。
- 用户忘记保存结果或关闭编辑器：已完成任务及其结果不因页面退出而消失，按隐私设置清理临时输入副本。

---

## 9. 版本范围与 Agent 实施计划

| 阶段 | 目标 | 必须交付 | 验收方法 |
|---|---|---|---|
| **M0 环境确认** | 复用电脑 Flutter，创建工程基础 | SDK/设备检查结果、可运行空项目、README | `flutter doctor -v` 可诊断，工程可编译运行 |
| **M1 UI 框架** | 完成 A 方案暗色设计 | 首页、作品、技能、我的/设置、路由、主题组件、空态 | 真机/模拟器截图和高保真图对照，无溢出 |
| **M2 单图导入+编辑** | 建立离线端到端交互 | Photo Picker、私有副本、编辑器、提示词、Skill、MockAdapter | 不联网即可选图 → Mock 生成 → 对比页 |
| **M3 模型设置+真实请求** | 支持一个真实图像编辑协议 | 密钥安全存储、Provider 管理、真实 adapter、失败处理 | 用**用户自己的测试 Key** 完成一次真实单图编辑；不把 Key 提交仓库 |
| **M4 历史与导出** | 完整可用修图闭环 | 本地历史、前后对比、保存相册、分享、重新编辑 | 保存后系统相册可见；原图保持不变 |
| **M5 稳定与验收** | 可发布的内部测试包 | 适配 / 错误 / 性能测试、调试文档、APK | `flutter analyze` 和测试通过；真机验证 |
| **P1 增强** | 非首发 | 多图/批处理、收藏增强、协议扩展、独立图库 | 单独评审与排期 |
| **P2 远期** | 非首发 | 局部蒙版、图层、预设云同步、插件生态 | 不影响 MVP 架构 |

### 9.1 M1 UI 验收（页面）

- [ ] 启动页 / 品牌 Lenscript，非旧名称“AI 修图 App”。
- [ ] 主页面使用 `#0B0B0C` 暗底 + `#F8D24B` 金色 CTA。
- [ ] 首页包含摄影主视觉、开始修图、精选技能、最近作品（可空态）。
- [ ] 作品、技能、我的和设置页面可以互相导航。
- [ ] 编辑器有图片预览、Skill 入口、可编辑提示词、主生成按钮。
- [ ] 结果页支持至少“并排”对比，最终完成拖动式分割线。
- [ ] UI 在至少 360dp 和 412dp 左右宽度下没有 Overflow，安全区正常。

### 9.2 M3–M5 功能验收（必须真实可用）

- [ ] 单张 JPG/PNG 通过系统照片选择器进入编辑器。
- [ ] 可自定义提示词；选 Skill 后能够修改最终文本。
- [ ] 设置页可以安全保存、切换、删除至少一个 Provider 配置。
- [ ] “连接检查”与“可能计费的真实修图测试”有不同的提示与行为。
- [ ] 完成一次真正的图片输入 → 远程模型编辑 → 图片结果返回，不是本地假滤镜。
- [ ] 生成错误准确显示，允许用户显式重试；重复点击不会重复提交。
- [ ] 结果可以查看前后对比、保存至系统相册、分享、在作品历史里重新打开。
- [ ] 原图绝不被覆盖，API Key 不出现在普通日志 / 数据库 / UI 截图中。
- [ ] 离线、授权被拒绝、模型不支持、超时、网络失败等都有明确反馈。
- [ ] `flutter analyze`、单元测试、主要 Widget 测试、至少一台 Android 真机的完整流程通过。

### 9.3 建议测试矩阵

| 范围 | 测试 |
|---|---|
| 纯逻辑单元测试 | Skill JSON 解析、模板变量展开、任务状态机、配置校验、错误映射、路径安全 |
| Widget 测试 | 首页空态、设置保存与遮掩 Key、编辑器输入、按钮禁用、结果前后对比 |
| 协议契约测试 | Mock HTTP 返回正确图像、401/429/5xx、非图片响应、超时、用户取消 |
| 安卓真机 | Android Photo Picker、保存到相册、系统分享、后台恢复、深色导航栏、不同屏幕 |
| 性能 | 高分辨率照片缩略图加载、OOM 风险、多个历史缩略图滑动流畅性、缓存清理 |

---

## 10. 推荐首发 MVP 实际体验

**初次启动：** 用户打开 Lenscript → 精致首页 / 无历史空态 → 点击“开始修图” → 系统选中照片 → 编辑器显示原图 → 选择“画质增强”或输入自定义提示词 → 首次生成时引导到“设置 → 模型与 API” → 添加支持图片编辑的 Provider / Key / Model → 返回编辑器 → 提示远程上传和计费 → 点击生成 → 等待 / 失败重试 → 结果页拖动前后对比 → 保存相册 → 作品列表可回看。

**第二次使用：** 打开首页 → 最近作品可见 → 可以复制上次提示词或从技能库使用已收藏模板 → 快速生成第二个独立结果。

这条路径即首发成功标准。优先确保体验真实、稳定，再实现多图和复杂模型管理。

---

## 11. Agent 最终交付清单

交付时需要包含以下内容，不能只给 UI 截图：

1. 可在现有 Flutter 环境打开的完整源代码工程（`pubspec.yaml`、`lib/`、`android/`、素材资源、测试）。
2. 本文档原样保存在工程 `docs/Lenscript_建设方案_Flutter_Android.md`；UI 参考图放在 `docs/assets/` 或保留相对链接可解析的同名路径。
3. 工程 `README.md` 说明环境、运行方式、真实 API 配置位置、Mock 模式、测试命令、构建指令。
4. 能直接运行/安装的 Android Debug APK；如可行，另产 Release APK（签名与分发配置另行处理），记录实际生成路径。
5. 真实运行截图（首页、选图、编辑、技能库、结果、设置）和一段简短的测试说明；不能用 AI 设计效果图充当运行截图。
6. 变更日志、已完成 / 尚未完成的功能表、测试结果和已知问题（含 API 适配范围）。
7. 确认无真实 API Key、含个人照片、未经授权图库素材被提交至仓库。

**推荐 Agent 启动命令（示例；以实际设备与项目路径为准）：**

```bash
flutter --version
flutter doctor -v
flutter devices
# 如果尚无工程：
flutter create --platforms=android lenscript
cd lenscript
flutter pub get
flutter analyze
flutter test
flutter run
# 开发调试包（完成基础功能后）：
flutter build apk --debug
```

### Agent 工作报告格式

每个里程碑输出：`当前阶段 | 已完成功能 | 运行/测试证据 | 截图路径 | 阻塞问题 | 下一阶段`。对无法验证的厂商 API 兼容性、硬件环境、Android 版本等，必须明确注明“尚未验证”，不得直接写“支持”。

---

## 12. 资料与参考（供 Agent 核对）

以下链接用于核对当前规范，不是要求全部引入：

- Flutter 官方 App 架构指南：<https://docs.flutter.dev/app-architecture/guide>
- Flutter 架构建议：<https://docs.flutter.dev/app-architecture/recommendations>
- Flutter `image_picker`：<https://pub.dev/packages/image_picker>
- Android Photo Picker：<https://developer.android.com/training/data-storage/shared/photo-picker>
- Android 权限最小化：<https://developer.android.com/privacy-and-security/minimize-permission-requests>
- Android 14 相册部分访问：<https://developer.android.com/about/versions/14/changes/partial-photo-video-access>
- Flutter `flutter_secure_storage`：<https://pub.dev/packages/flutter_secure_storage>
- Flutter `photo_manager`（未来独立相册时再评估）：<https://pub.dev/packages/photo_manager>

**重要说明：** 文档中的 Flutter 插件 / API 架构属于建议实现，不等于已经测试通过。Agent 应以实际机器上 Flutter / Android SDK 版本与官方稳定文档为准，先用 Mock 完成页面和状态流，再对接真实图片编辑协议。

---

## 附录 A. 设计素材与相对路径

```text
Lenscript_Project_Plan/
├── Lenscript_建设方案_Flutter_Android.md   # 本文档
├── assets/
│   ├── ui-dark-core-hires.png              # A 主视觉+核心界面，优先参考
│   ├── ui-dark-full-flow-hires.png         # 全流程参考
│   ├── lenscript-ui-design-system.jpg      # 主视觉压缩版
│   ├── lenscript-ui-full-flow.jpg          # 全流程压缩版
│   ├── screen-home.jpg
│   ├── screen-photo-picker.jpg
│   ├── screen-editor.jpg
│   ├── screen-skills.jpg
│   ├── screen-prompt.jpg
│   ├── screen-result.jpg
│   ├── screen-settings.jpg
│   ├── screen-model-reference.jpg
│   └── inspiration-original-references.jpg
└── examples/
    ├── design_tokens.json
    └── skill_example.json
```

> **交付使用方式：** 发送整个 ZIP 压缩包给 Agent，解压后打开本 Markdown；文内的图片路径均为相对路径。只单独复制 Markdown 而不复制 `assets/`，将无法显示设计图。建议把这套文件整体放在 Flutter 工程 `docs/` 文件夹里。
