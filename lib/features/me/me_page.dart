import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/widgets/ls_card.dart';

class MePage extends StatefulWidget {
  const MePage({super.key});

  @override
  State<MePage> createState() => _MePageState();
}

class _MePageState extends State<MePage> {
  int _works = 0;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    AppScope.of(context).historyRepo.count().then((c) {
      if (mounted) setState(() => _works = c);
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppServices s = AppScope.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: s.controller,
          builder: (context, _) {
            final int favorites = s.controller.favorites.length;
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenH, AppSpacing.x4, AppSpacing.screenH, AppSpacing.x8),
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: AppColors.goldGradient),
                        borderRadius: AppRadius.allLarge,
                      ),
                      child: Icon(Icons.auto_awesome, color: AppColors.primaryOn, size: 28),
                    ),
                    const SizedBox(width: AppSpacing.x3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Lenscript', style: AppTypography.title),
                          const SizedBox(height: 2),
                          Text('用语言重塑影像', style: AppTypography.caption),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.x5),
                LsCard(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.x4),
                  child: Row(
                    children: <Widget>[
                      _stat('作品', '$_works'),
                      _divider(),
                      _stat('收藏', '$favorites'),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.x5),
                Text('管理与设置', style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
                const SizedBox(height: AppSpacing.x2),
                LsCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: <Widget>[
                      _menu(Icons.tune_rounded, '设置', () => context.push('/settings')),
                      _sep(),
                      _menu(Icons.hub_outlined, '模型与 API', () => context.push('/settings/providers')),
                      _sep(),
                      _menu(Icons.storage_outlined, '存储与隐私', () => context.push('/settings/storage')),
                      _sep(),
                      _menu(Icons.info_outline_rounded, '关于 Lenscript', () => context.push('/settings/about')),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.x6),
                Center(
                  child: Text('Lenscript · 本地优先 · BYOK',
                      style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Expanded(
      child: Column(
        children: <Widget>[
          Text(value, style: AppTypography.title.copyWith(fontSize: 22)),
          const SizedBox(height: 2),
          Text(label, style: AppTypography.caption),
        ],
      ),
    );
  }

  Widget _divider() => Container(width: 1, height: 32, color: AppColors.divider);

  Widget _sep() => Divider(height: 1, color: AppColors.divider);

  Widget _menu(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x4, vertical: AppSpacing.x4),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: AppColors.textSecondary),
            const SizedBox(width: AppSpacing.x3),
            Expanded(child: Text(label, style: AppTypography.body)),
            Icon(Icons.chevron_right, size: 18, color: AppColors.textTertiary),
          ],
        ),
      ),
    );
  }
}
