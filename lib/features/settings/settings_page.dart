import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/models/enums.dart';
import '../../core/widgets/ls_card.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final AppServices s = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListenableBuilder(
        listenable: s.controller,
        builder: (context, _) {
          final provider = s.controller.defaultProvider;
          final String providerSub = provider == null
              ? '尚未配置 · 内置 Mock 可离线体验'
              : '${provider.displayName} · ${provider.protocolType.label}';
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.screenH),
            children: <Widget>[
              LsCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: <Widget>[
                    _tile(context, Icons.hub_outlined, '模型与 API', providerSub,
                        () => context.push('/settings/providers')),
                    _sep(),
                    _tile(context, Icons.tune_rounded, '生成偏好', '质量 / 输出格式 / 超时 / 上传尺寸',
                        () => context.push('/settings/preferences')),
                    _sep(),
                    _tile(context, Icons.palette_outlined, '外观', '深色 / 浅色 / 跟随系统',
                        () => context.push('/settings/appearance')),
                    _sep(),
                    _tile(context, Icons.storage_outlined, '存储与隐私', '清理缓存 / 保留策略 / 数据说明',
                        () => context.push('/settings/storage')),
                    _sep(),
                    _tile(context, Icons.info_outline_rounded, '关于', '版本 / 许可 / 反馈',
                        () => context.push('/settings/about')),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.x5),
              LsCard(
                color: AppColors.surface,
                child: Row(
                  children: <Widget>[
                    Icon(Icons.shield_outlined, size: 18, color: AppColors.accentCool),
                    const SizedBox(width: AppSpacing.x2),
                    Expanded(
                      child: Text(
                        'Lenscript 不内置共享密钥。API Key 仅存于设备安全存储，不写入数据库或日志。',
                        style: AppTypography.caption,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sep() => Divider(height: 1, color: AppColors.divider);

  Widget _tile(BuildContext context, IconData icon, String title, String sub, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x4, vertical: AppSpacing.x4),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 22, color: AppColors.textSecondary),
            const SizedBox(width: AppSpacing.x3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: AppTypography.bodyStrong),
                  const SizedBox(height: 2),
                  Text(sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: AppColors.textTertiary),
          ],
        ),
      ),
    );
  }
}
