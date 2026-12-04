# Lenscript · Reimagine Images with Language

[简体中文](README.md) | **English**

Lenscript is an Android AI photo-editing app built with Flutter. Pick a photo, bring your own model credentials, and edit with natural-language prompts or built-in Skill templates. Compare before/after, save to the gallery, share, or continue editing.

> **Positioning**: a personal BYOK (Bring Your Own Key) image workbench, not a hosted SaaS, with no vendor account bundled in the app.
>
> **Public release**: `v1.0.0` (`versionCode 1`, Android Debug APK, see [Releases](https://github.com/jdt177/Lenscript/releases/latest)).
>
> **Feedback**: [open a GitHub Issue](https://github.com/jdt177/Lenscript/issues) or email `jiangdt2000@gmail.com`.

![Home](docs/screenshots/01_home.png)

## Features

- **End-to-end AI editing**: pick → choose a Skill or write a prompt → generate → before/after compare → save / share / re-edit.
- **94 built-in skills**: portrait retouching, film looks, Japanese/Korean styles, creative stylization, composites, restoration, e-commerce covers, landscape/travel, and more. Search, favorite, and filter skills.
- **Multi-image skills**: skills declare `minImages / maxImages` (e.g. two-person composite needs 2 photos; travel 3×3 grid needs 3–9; Polaroid collage accepts 1–9). The app blocks generation with a clear message until enough photos are selected.
- **Batch & queue**: multi-select batch submission, background generation queue, queue badge, failure details and retry. Batch mode automatically excludes skills that require multiple input photos.
- **Local-first privacy**: originals are never overwritten; imports are copied into the app's private working folder. API keys live only in the platform secure store, never in SQLite, logs, or UI snapshots.
- **Appearance**: dark / light / system theme, custom launcher icon, configurable history retention.

<table>
<tr>
<td><img src="docs/screenshots/03_editor.png" width="260" alt="Editor"></td>
<td><img src="docs/screenshots/04_skills.png" width="260" alt="Skills"></td>
<td><img src="docs/screenshots/06_result.png" width="260" alt="Result"></td>
</tr>
</table>

## Supported image-editing protocols

Lenscript is a BYOK client. Open **Settings → Models & API → Add Provider**, then enter `Base URL`, model ID and API key:

| Protocol | Endpoint / notes | Example models |
|---|---|---|
| OpenAI Images Edits | `POST {Base}/images/edits`, Bearer auth | Any model provided by your endpoint (e.g. `gpt-image-2`) |
| Azure OpenAI | `/openai/deployments/{deployment}/images/edits`, `api-key` header | Your deployment name |
| Alibaba DashScope · Wanx | Async `image2image/image-synthesis` + polling | `wanx2.1-imageedit` |
| Alibaba DashScope · Qwen-Image-Edit | `multimodal-generation/generation`, synchronous | `qwen-image-3.0-pro` / `qwen-image-3.0` |
| Volcengine Ark · Seedream | `/api/v3/images/generations`, base64 input | `doubao-seededit-3-0-i2i-250628` |
| Google Gemini image | `generateContent`, `inline_data` | `gemini-2.5-flash-image` |

> Adapters live in `lib/core/providers/*_adapter.dart`. Field and size support differ by provider; use **Check connection** first and always follow the provider's latest official documentation.

## Connect Codex / GPT-Image through Magpie

Lenscript can use **Magpie**, a local gateway that exposes a logged-in Codex/GPT-Image session as an OpenAI-compatible endpoint. See the step-by-step guide (Chinese):

**[docs/Codex接入教程.md](docs/Codex接入教程.md)**

## Requirements & run

| Component | Verified version |
|---|---|
| Flutter | 3.50.1 stable (Dart 3.14.0) |
| JDK | 17.0.21 (Temurin) |
| Android SDK | platform android-36 / build-tools 36.0.0 / platform-tools |
| Gradle | 9.5.0 (AGP 9.3.1 / Kotlin 2.4.20) |

```bash
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn

flutter pub get
flutter analyze        # expected: No issues found!
flutter test           # unit + widget tests
flutter build apk --debug
```

Output: `build/app/outputs/flutter-apk/app-debug.apk` (package `com.lenscript.lenscript`, minSdk 24 / targetSdk 36).

> Flutter 3.50 splits Material into `package:material_ui`; all source files import `package:material_ui/material_ui.dart`. Windows desktop preview requires Developer Mode for plugin symlinks; otherwise use an Android device/emulator.

## Project layout (feature-first)

```
lib/
  app/            # theme tokens, router, DI container, global controllers, draft
  core/
    models/       # ProviderProfile / Skill / GenerationJob / enums
    providers/    # ImageEditAdapter + per-provider adapters + registry
    services/     # generation, queue, prompt guard, re-edit source resolver
    storage/      # SQLite, secure storage, provider/skill/settings/history repos
    media/        # image import, preprocessing / multi-image composer, gallery, share
    widgets/      # shared buttons/cards/empty states/before-after slider
  features/       # home/picker/editor/skills/generation/results/works/me/settings/shell
assets/
  skills/         # built-in Skill JSON and covers
  demo/           # AI-generated demo photos
  fonts/          # Noto Sans SC
test/             # unit + widget tests
test_screenshots/ # golden screenshot tests
docs/             # design notes, model access, Codex guide, screenshots
```

## Data & privacy

- Originals are never overwritten. Imports are copied into a private working folder; results are written to `outputs/`.
- API keys are stored only in `flutter_secure_storage` and are never written to the repository, SQLite, logs, or UI snapshots.
- Before a real request, the app asks for confirmation that photos will be uploaded to a third-party service. Usage costs are billed to your own provider account.
- No vendor accounts are bundled and no cloud relay is operated by this project.

## Disclaimer & asset rights

- This project is for **learning, research and personal use only**, with no commercial service or warranty.
- Some demo photos, skill covers, icons and other assets are **AI-generated** or come from publicly available web sources. Copyright belongs to the respective owners. **If you are a rights holder and want content removed, please open a GitHub Issue or email `jiangdt2000@gmail.com`; we will remove or replace it promptly.**
- You are responsible for the photos, prompts and generated results you use. Do not use them to infringe portrait rights, copyright, trademarks, or violate applicable law.
- This project is not affiliated with or endorsed by OpenAI, Azure, Alibaba Cloud, Volcengine or Google. Follow each provider's terms, billing and content policies.

See **[DISCLAIMER.md](DISCLAIMER.md)** for the full text and **[NOTICE.md](NOTICE.md)** for third-party assets and open-source components.

## License

- **Source code**: MIT License, see [LICENSE](LICENSE).
- **Built-in skill prompts and demo assets**: for demonstration and personal learning only; third-party asset/trademark rights remain with their owners, see [NOTICE.md](NOTICE.md).
