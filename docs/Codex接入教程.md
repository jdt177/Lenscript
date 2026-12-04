# Lenscript 接入 Codex / GPT-Image 教程（含多种方案）

> 本文说明如何把 Codex / GPT-Image 能力接入 Lenscript。主线是 **Magpie 本地网关**，同时给出官方 API、Azure、OpenAI 兼容网关和国内图像 API 等备选方案。
>
> 适用范围：个人学习与自用。不要把网关直接暴露到公网；不要在本仓库、Issue 或日志中提交 API Key、访问令牌、私人照片或内网地址。

## 0. 备选方案总览

先按自己的条件选一条路线；下文第 1–3 节以 **方案 A：Magpie 本地网关** 为主线，其他方案见第 6 节。

| 方案 | 适合场景 | 需要准备 | 合规/稳定性 | 是否用 Codex 订阅 |
|---|---|---|---|---|
| **A. Magpie 本地网关** | 电脑已登录 Codex，手机在同一局域网或 Tailscale | 电脑常开、Magpie、Codex 登录 | 个人自用；不要暴露公网 | 是 |
| **B. Magpie + Tailscale Serve** | 不在同一 Wi-Fi，但不想让手机装 VPN | Tailscale 账号 | 仅 tailnet 可见 | 是 |
| **C. 官方 OpenAI API Key** | 想长期稳定使用、愿意按量付费 | OpenAI API Key | 最直接、合规性最好 | 否（走官方 API） |
| **D. Azure OpenAI** | 企业/区域数据合规、已有 Azure 资源 | Azure 资源、部署名、api-key | 企业级合规 | 否 |
| **E. 自建/第三方 OpenAI 兼容网关** | 已有 one-api、new-api、LiteLLM、FastAIToken 等统一入口 | 网关地址、Key、确认支持 `/images/edits` | 取决于服务提供方 | 可选 |
| **F. 国内官方图像编辑 API** | 不想使用 OpenAI 系，或需要国内网络 | 阿里云 DashScope、火山 Ark、Google Gemini 等 Key | 按各平台条款 | 否 |

> **不推荐**：在 App 内嵌 ChatGPT/Codex 账号登录、逆向客户端接口或复用他人账号。这违反 OpenAI 等服务条款，Lenscript 也不提供此类能力。

## 0.1 主线链路（方案 A：Magpie）

```
Lenscript（Android 手机）
        │  HTTP /v1/images/edits（OpenAI Images Edits 协议）
        ▼
Magpie 本地网关（Windows，默认 127.0.0.1:3425）
        │  使用本机已登录的 Codex / GPT-Image 能力
        ▼
OpenAI Codex / GPT-Image 服务
```

- Lenscript **不内置** Codex 登录，也不复用任何账号密码；它只按 OpenAI 兼容协议发送图片编辑请求。
- Codex 的登录、配额和订阅在 **Magpie 所在电脑**上完成；手机只访问 Magpie 暴露的本地/内网地址。
- 如果 Codex 的订阅或网关不可用，Lenscript 会按普通 OpenAI 兼容服务报错；这不是 Lenscript 的账号体系。

## 1. 准备 Magpie

1. 在 Windows 电脑上安装并启动 Magpie（本项目开发时使用 `magpie` 的本地网关，监听端口 `3425`）。
2. 在 Magpie 中登录你的 Codex 账号，确认可以看到可用的图像模型（例如 `codex/gpt-image-2`，实际名称以 Magpie 当前模型列表为准）。
3. 在电脑浏览器或 PowerShell 验证网关：

```powershell
# 默认仅本机可访问
curl.exe http://127.0.0.1:3425/v1/models
```

如果返回 JSON 模型列表，说明 Magpie 网关已经工作。

> 如果 Magpie 的端口或路径不是 `3425`，请以你实际配置为准；下文示例统一用 `3425`。

## 2. 让手机能访问 Magpie

### 方案 A：同一局域网（最简单）

1. 手机和电脑连接同一个 Wi-Fi / 局域网。
2. 查电脑的局域网 IP（Windows）：

```powershell
ipconfig
```

找到类似 `192.168.x.x` 或 `10.x.x.x` 的 IPv4 地址。
3. 允许 Windows 防火墙放行 `3425` 端口（需要管理员权限），或临时在专用网络允许 Magpie。
4. 在手机浏览器访问：

```
http://<电脑局域网IP>:3425/v1/models
```

能返回 JSON 才继续。

### 方案 B：Tailscale（不在同一 Wi-Fi 时）

1. 电脑和手机都安装并登录同一个 Tailscale 账号。
2. 在电脑查 Tailscale IP：

```powershell
tailscale ip -4
```

得到类似 `100.x.x.x` 的地址。
3. 在手机浏览器访问：

```
http://<电脑Tailscale IP>:3425/v1/models
```

4. 如果只想用 Tailscale Serve 暴露（不需要手机装 VPN 客户端时）：

```powershell
# 在 Magpie 所在电脑执行；将 3425 暴露给 tailnet
tailscale serve --bg --http=3425 127.0.0.1:3425
tailscale serve status
```

之后使用：

```
http://<机器名>.<你的tailnet>.ts.net:3425/v1
```

> `100.x`、`192.168.x`、`10.x`、`172.16–31.x`、`.ts.net` 等私有地址在 Lenscript 中允许使用明文 `http`；**公网地址请使用 https**，不要把 `3425` 端口映射到公网。

## 3. 在 Lenscript 中配置 Provider

打开 App：**我的 → 设置 → 模型与 API → 添加配置**。

| 字段 | 填写内容 |
|---|---|
| 展示名 | `Codex · GPT-Image（Magpie）`（可自定义） |
| 协议类型 | **OpenAI 图像编辑（`/images/edits`）** |
| Base URL | `http://<电脑IP或Tailscale地址>:3425/v1` |
| 模型 ID | `codex/gpt-image-2`（以 Magpie `/v1/models` 返回为准） |
| API Key | 若 Magpie 网关要求 token，填 Magpie 的访问令牌；若网关不校验，填任意非空占位值（如 `local`），因为 Lenscript 的 OpenAI 协议要求存在本地凭证 |
| 设为默认 | 按需打开 |

保存后：

1. 在「模型与 API」页点该配置的 **检查连接**（Lenscript 会请求网关的 `/models`）。
2. 回到修图工作台，选择照片和技能/提示词，点「开始生成」。
3. 首次会弹出「图片将上传到第三方服务」确认；确认后才会真正请求 Magpie。

### 已内置的快捷预设

在「模型与 API」页点 **⚡ 添加 Magpie 预设**，会自动预填：

- 展示名：`ChatGPT · GPT-Image（Magpie）`
- 协议：OpenAI 图像编辑
- Base URL：`http://<你的Magpie地址>:3425/v1`
- 模型：`codex/gpt-image-2`

你只需按实际情况修改 Base URL 并填写 Key。

## 4. 常见问题

| 现象 | 排查 |
|---|---|
| `Connection refused` / 无法连接 | Magpie 未启动；端口不是 3425；手机与电脑不在同一网络；Windows 防火墙没有放行 |
| 401 / 403 | Magpie 要求访问令牌但 App 填错；或占位 Key 被网关拒绝。检查 Magpie 的鉴权配置 |
| 404 于 `/images/edits` | 当前 Magpie/模型不支持图像编辑路由；升级 Magpie 或改用支持 edits 的模型/网关 |
| 请求超时 | Codex 排队或额度不足；减少并发、稍后重试；检查 Magpie 窗口的日志 |
| 手机 Tailscale 访问超时 | 手机 Tailscale 隧道掉线：打开 Tailscale 并确认 Connected；关闭省电限制；必要时重新登录 |
| 图片上传被拒绝 | 确认使用的是私有网段 http 或 https；不要用公网 http；检查 App 首次上传确认是否已同意 |
| 模型名不对 | 先访问 `http://<地址>:3425/v1/models`，把返回的真实模型 ID 填入 App |

## 5. 安全与合规

- 本项目仅用于个人学习与自用；不要把 Magpie 网关暴露到公网，也不要在公开仓库/Issue 中粘贴内网地址、访问令牌或私人照片。
- Codex 的账号、订阅和配额受 OpenAI 服务条款约束；请使用自己的账号，并遵守其使用政策。Lenscript 不提供账号共享、逆向接口或绕过限制的功能。
- API Key / 访问令牌只保存在手机系统安全存储中；发布截图、日志或 GitHub 材料前请先脱敏。
- 素材和第三方内容的版权/侵权处理细则见项目根目录 [DISCLAIMER.md](../DISCLAIMER.md) 与 [NOTICE.md](../NOTICE.md)。

## 6. 其他备选方案接入要点

以下方案都在 Lenscript「模型与 API → 添加配置」中填写，只是协议、Base URL、模型不同。

### 6.1 方案 C：官方 OpenAI API Key

- 协议：OpenAI 图像编辑
- Base URL：`https://api.openai.com/v1`
- 模型：按 OpenAI 当前支持的图像编辑模型填写（例如 `gpt-image-1` 或服务端列出的新模型）
- Key：OpenAI API Key。不需要 Codex 登录，费用按 OpenAI 官方计费。
- 先确认 `GET https://api.openai.com/v1/models` 可用，并且账号/组织确实能调用 `/v1/images/edits`。

### 6.2 方案 D：Azure OpenAI

- 协议：Azure OpenAI 图像编辑
- Base URL：`https://<资源名>.openai.azure.com`
- 模型：填写你的**部署名**（deployment name），不是模型名
- Key：Azure 资源密钥（`api-key`）
- API 版本默认 `2025-04-01-preview`，按资源实际支持的版本调整。

### 6.3 方案 E：自建/第三方 OpenAI 兼容网关

- 协议：OpenAI 图像编辑
- Base URL：网关的 `/v1` 地址，例如 `https://fast.ns.tisoz.com/v1`
- 模型：按网关真实模型列表填写（例如 `gpt-image-2`）
- 先验证 `GET /v1/models` 和 `POST /v1/images/edits`；很多中转站只实现 `/images/generations`，不支持 edits 时会返回 404。
- 自建可选 one-api、new-api、LiteLLM，把多个上游统一成 OpenAI 兼容接口。Key 不要写进仓库。

### 6.4 方案 F：国内官方图像编辑 API

Lenscript 已内置对应协议，直接在「添加配置」选择即可：

| 平台 | 协议 | Base URL | 模型 |
|---|---|---|---|
| 阿里云百炼 DashScope（千问图像） | DashScope Qwen 图像编辑 | `https://dashscope.aliyuncs.com` | `qwen-image-3.0-pro` 等 |
| 阿里云百炼 Wanx | DashScope Wanx 图像编辑 | 同上 | Wanx 系列 |
| 火山方舟 Seedream | 火山 Seedream 图像编辑 | `https://ark.cn-beijing.volces.com/api/v3` | 你的推理接入点/模型 ID |
| Google Gemini | Gemini 图像编辑 | `https://generativelanguage.googleapis.com` | `gemini-2.5-flash-image` 等 |

- 这些平台不依赖 Codex 订阅，按各自控制台计费和条款；具体可用模型以控制台为准。
- 使用前同样点「检查连接」，并确认支持图像编辑（`/images/edits` 或对应的 image2image 接口）。

## 7. 参考

- [Lenscript 模型接入说明](模型接入说明_v1.5.0.md)
- [Lenscript 主 README](../README.md)
- 项目源码：`lib/core/providers/openai_image_adapter.dart`（OpenAI Images Edits 适配器）
