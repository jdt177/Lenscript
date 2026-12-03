import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/widgets/ls_card.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('关于')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenH),
        children: <Widget>[
          const SizedBox(height: AppSpacing.x6),
          Center(
            child: Column(
              children: <Widget>[
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: AppColors.goldGradient),
                    borderRadius: AppRadius.allLarge,
                  ),
                  child: Icon(Icons.auto_awesome, color: AppColors.primaryOn, size: 36),
                ),
                const SizedBox(height: AppSpacing.x3),
                Text('Lenscript', style: AppTypography.title),
                const SizedBox(height: 4),
                Text('用语言重塑影像 · v1.22.0', style: AppTypography.caption),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.x6),
          LsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('关于本应用', style: AppTypography.bodyStrong),
                const SizedBox(height: AppSpacing.x2),
                Text(
                  'Lenscript 是一款面向 Android 的 AI 影像编辑工具：从手机选择照片，'
                  '调用你自己配置的 AI 图像编辑模型，通过自然语言或技能模板完成修图，并对结果进行对比、保存与复用。',
                  style: AppTypography.body.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.x3),
          ListTile(
            shape: RoundedRectangleBorder(borderRadius: AppRadius.allLarge),
            tileColor: AppColors.surface,
            leading: Icon(Icons.article_outlined, color: AppColors.textSecondary),
            title: const Text('开源许可'),
            trailing: Icon(Icons.chevron_right, color: AppColors.textTertiary),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'Lenscript',
              applicationVersion: '1.22.0',
            ),
          ),
          const SizedBox(height: AppSpacing.x3),
          LsCard(
            child: Row(
              children: <Widget>[
                Icon(Icons.mail_outline_rounded, size: 18, color: AppColors.textSecondary),
                const SizedBox(width: AppSpacing.x2),
                Expanded(
                  child: Text('反馈：feedback@lenscript.app',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(color: AppColors.textSecondary)),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.x6),
          Center(
            child: Text('Mock 结果仅为本地示意，不代表真实模型输出。',
                style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
          ),
        ],
      ),
    );
  }
}
