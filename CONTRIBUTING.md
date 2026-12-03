# Contributing

感谢你关注 Lenscript。这个项目以个人使用和学习为主，欢迎提交 Issue、建议或 Pull Request。

## 提交前

1. 先搜索已有 Issue，避免重复。
2. 不要在 Issue/PR 中粘贴 API Key、私人照片、完整请求日志或包含个人信息的截图。
3. 涉及第三方模型/平台的问题，请先确认是 App 适配问题还是对方服务限制，并在描述中附上平台、模型、错误码和脱敏后的最小复现。

## 开发约定

- Flutter 3.50 / Dart 3.14；统一使用 `package:material_ui/material_ui.dart`。
- 不要硬编码 API Key；所有凭证通过 `flutter_secure_storage`。
- 新增平台适配器时，必须实现 `ImageEditAdapter`，并在 `ProviderRegistry` 注册；不得在 UI 层直接拼接请求。
- 新增技能请使用 `assets/skills/*.json` 声明式格式；涉及多图请填写 `minImages` / `maxImages`。
- 提交前运行：

```bash
flutter analyze
flutter test
```

## 许可

提交的代码默认按 MIT License 授权；提交的素材/提示词请确保有权使用，并遵守 [NOTICE.md](NOTICE.md) 与 [DISCLAIMER.md](DISCLAIMER.md)。
