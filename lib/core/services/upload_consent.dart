import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_controller.dart';
import '../models/enums.dart';
import '../models/provider_profile.dart';

/// 上传授权同时绑定 HTTP origin 和适配器协议，模型或路径变化可以复用。
class UploadConsentTarget {
  const UploadConsentTarget._(this.origin, this.protocol);

  final String origin;
  final ProtocolType protocol;

  String get key => '${protocol.id} $origin';

  static UploadConsentTarget? forProvider(ProviderProfile provider) {
    final Uri? uri = Uri.tryParse(provider.baseUrl.trim());
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.authority.contains('@') ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.port < 1 ||
        uri.port > 65535) {
      return null;
    }
    return UploadConsentTarget._(uri.origin, provider.protocolType);
  }
}

/// 两个提交入口共享配置检查和上传确认，返回获准使用的配置快照。
Future<ProviderProfile?> prepareImageUpload(
  BuildContext context, {
  required AppController controller,
  required ProviderProfile? provider,
  required int imageCount,
}) async {
  void report(String message, {bool openSettings = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    if (openSettings) context.push<void>('/settings/providers');
  }

  bool isPageCurrent() =>
      context.mounted && ModalRoute.isCurrentOf(context) != false;

  if (provider == null || !provider.enabled) {
    report('尚未配置修图引擎，请先到设置中添加或启用引擎', openSettings: true);
    return null;
  }
  if (!provider.hasCapabilityImageEdit) {
    report('当前配置未声明支持图像编辑，请在设置中检查协议与能力');
    return null;
  }
  if (provider.protocolType == ProtocolType.mock) return provider;

  final UploadConsentTarget? target = UploadConsentTarget.forProvider(provider);
  if (target == null || provider.modelId.trim().isEmpty) {
    report('请到设置中检查 Base URL 和模型 ID', openSettings: true);
    return null;
  }

  final bool hasCredential;
  try {
    hasCredential = await controller.providerHasCredential(provider);
  } catch (_) {
    if (isPageCurrent()) report('无法读取 API Key，请到设置中检查凭证');
    return null;
  }
  if (!context.mounted || ModalRoute.isCurrentOf(context) == false) return null;
  if (!hasCredential) {
    report('当前配置缺少 API Key，请到设置中补充', openSettings: true);
    return null;
  }
  if (controller.preferences.privacyConsentTarget == target.key) return provider;

  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('发送图片前请确认'),
      content: Text(
        '本次修图会将 $imageCount 张图片和提示词发送到 ${target.origin}。\n'
        '协议：${target.protocol.label}\n'
        '服务方可能按其政策处理数据并计费。',
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('我已知晓并继续'),
        ),
      ],
    ),
  );
  if (confirmed != true || !isPageCurrent()) return null;

  try {
    await controller.savePreferences(
      controller.preferences.copyWith(privacyConsentTarget: target.key),
    );
  } catch (_) {
    if (isPageCurrent()) report('无法保存上传授权，请重试');
    return null;
  }
  return isPageCurrent() ? provider : null;
}
