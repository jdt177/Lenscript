import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/storage/settings_repository.dart';
import '../../core/widgets/ls_card.dart';
import '../../core/widgets/primary_button.dart';

class PreferencesPage extends StatefulWidget {
  const PreferencesPage({super.key});

  @override
  State<PreferencesPage> createState() => _PreferencesPageState();
}

class _PreferencesPageState extends State<PreferencesPage> {
  late AppPreferences _prefs;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prefs = AppScope.of(context).controller.preferences;
  }

  Future<void> _save() async {
    await AppScope.of(context).controller.savePreferences(_prefs);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已保存生成偏好')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('生成偏好')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenH),
        children: <Widget>[
          Text('仅展示并传递当前协议真正支持的参数，避免随意传参导致失败。',
              style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
          const SizedBox(height: AppSpacing.x4),
          _section('图像质量', child: _dropdown<String>(
            value: _prefs.quality,
            items: const <String, String>{'auto': '自动', 'low': '标准', 'medium': '较高', 'high': '高'},
            onChanged: (v) => setState(() => _prefs = _prefs.copyWith(quality: v)),
          )),
          const SizedBox(height: AppSpacing.x3),
          _section('输出格式', child: _dropdown<String>(
            value: _prefs.outputFormat,
            items: const <String, String>{'png': 'PNG', 'jpeg': 'JPEG'},
            onChanged: (v) => setState(() => _prefs = _prefs.copyWith(outputFormat: v)),
          )),
          const SizedBox(height: AppSpacing.x3),
          _section('请求超时', child: _dropdown<int>(
            value: _prefs.timeoutSeconds,
            items: const <int, String>{60: '60 秒', 120: '120 秒', 180: '180 秒', 300: '300 秒'},
            onChanged: (v) => setState(() => _prefs = _prefs.copyWith(timeoutSeconds: v)),
          )),
          const SizedBox(height: AppSpacing.x3),
          _section('最大上传边长', child: _dropdown<int>(
            value: _prefs.maxUploadEdge,
            items: const <int, String>{1024: '1024 px', 2048: '2048 px', 4096: '4096 px'},
            onChanged: (v) => setState(() => _prefs = _prefs.copyWith(maxUploadEdge: v)),
          )),
          const SizedBox(height: AppSpacing.x5),
          PrimaryButton(label: '保存', icon: Icons.save_outlined, onPressed: _save),
        ],
      ),
    );
  }

  Widget _section(String label, {required Widget child}) {
    return LsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppTypography.bodyStrong),
          const SizedBox(height: AppSpacing.x2),
          child,
        ],
      ),
    );
  }

  Widget _dropdown<T>({
    required T value,
    required Map<T, String> items,
    required ValueChanged<T> onChanged,
  }) {
    return DropdownButtonFormField<T>(
      value: value,
      isExpanded: true,
      items: items.entries
          .map((e) => DropdownMenuItem<T>(value: e.key, child: Text(e.value)))
          .toList(),
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}
