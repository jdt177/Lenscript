import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/widgets/ls_card.dart';

class AppearancePage extends StatefulWidget {
  const AppearancePage({super.key});

  @override
  State<AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends State<AppearancePage> {
  static const List<MapEntry<String, String>> _modes = <MapEntry<String, String>>[
    MapEntry<String, String>('dark', '深色'),
    MapEntry<String, String>('light', '浅色'),
    MapEntry<String, String>('system', '跟随系统'),
  ];

  Future<void> _setMode(String mode) async {
    final AppServices s = AppScope.of(context);
    await s.controller
        .savePreferences(s.controller.preferences.copyWith(themeMode: mode));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final AppServices s = AppScope.of(context);
    final String current = s.controller.preferences.themeMode;
    return Scaffold(
      appBar: AppBar(title: const Text('外观')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenH),
        children: <Widget>[
          Text('选择应用外观',
              style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
          const SizedBox(height: AppSpacing.x3),
          LsCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                for (int i = 0; i < _modes.length; i++) ...<Widget>[
                  if (i > 0) Divider(height: 1, color: AppColors.divider),
                  InkWell(
                    onTap: () => _setMode(_modes[i].key),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.x4, vertical: AppSpacing.x4),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            switch (_modes[i].key) {
                              'dark' => Icons.dark_mode_outlined,
                              'light' => Icons.light_mode_outlined,
                              _ => Icons.brightness_auto_outlined,
                            },
                            size: 22,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: AppSpacing.x3),
                          Expanded(
                            child: Text(_modes[i].value, style: AppTypography.bodyStrong),
                          ),
                          Icon(
                            current == _modes[i].key
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            color: current == _modes[i].key
                                ? AppColors.primary
                                : AppColors.textTertiary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.x4),
          Text('「跟随系统」会随手机的深色/浅色设置自动切换。',
              style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
        ],
      ),
    );
  }
}
