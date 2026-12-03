import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/models/enums.dart';
import '../../core/widgets/ls_card.dart';

class StoragePage extends StatefulWidget {
  const StoragePage({super.key});

  @override
  State<StoragePage> createState() => _StoragePageState();
}

class _StoragePageState extends State<StoragePage> {
  int _files = 0;
  int _bytes = 0;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _scan();
  }

  Future<void> _scan() async {
    try {
      final Directory input = await AppScope.of(context).imageImport.workingCopyDirectory();
      int count = 0;
      int bytes = 0;
      if (await input.exists()) {
        await for (final FileSystemEntity e in input.list(followLinks: false)) {
          if (e is File) {
            bytes += (await e.stat()).size;
            count++;
          }
        }
      }
      if (mounted) setState(() { _files = count; _bytes = bytes; });
    } catch (_) {}
  }

  Future<void> _clearCache() async {
    final bool? ok = await _confirm('清理工作副本', '将删除未被历史记录、草稿或队列使用的工作副本。继续？');
    if (ok != true || !mounted) return;
    final AppServices s = AppScope.of(context);
    try {
      final int removed = await s.imageImport.workingCopyCleanup.clear(
        inputDirectory: s.imageImport.workingCopyDirectory,
        historyPaths: s.historyRepo.allSourcePaths,
        livePaths: () => <String>[
          ?s.draft.image?.path,
          for (final item in s.queue.activeItems) item.job.sourceLocalPath,
        ],
        liveChanges: Listenable.merge(<Listenable>[s.draft, s.queue]),
      );
      if (!mounted) return;
      await _scan();
      _toast(removed == 0 ? '没有可清理的工作副本' : '已清理 $removed 个工作副本');
    } catch (_) {
      _toast('清理工作副本失败，请重试。');
    }
  }

  Future<void> _setKeepDays(int days) async {
    final AppServices s = AppScope.of(context);
    await s.controller
        .savePreferences(s.controller.preferences.copyWith(keepHistoryDays: days));
    int removed = 0;
    if (days > 0) {
      removed = await s.historyRepo
          .deleteOlderThan(DateTime.now().subtract(Duration(days: days)));
    }
    if (!mounted) return;
    setState(() {});
    _toast(days == 0
        ? '已设置：永久保留生成记录'
        : '已设置：只保留最近 $days 天${removed > 0 ? '，已清理 $removed 条旧记录' : ''}');
  }

  Future<void> _deleteAllWorks() async {
    final bool? ok = await _confirm('删除全部历史作品', '将删除本地全部生成记录（不删除系统相册中已保存的图片）。此操作不可恢复。');
    if (ok != true) return;
    final AppServices s = AppScope.of(context);
    final jobs = await s.historyRepo.all(limit: 100000);
    for (final j in jobs) {
      await s.historyRepo.delete(j.jobId);
    }
    if (!mounted) return;
    _toast('已删除全部历史作品');
  }

  Future<void> _deleteAllProviders() async {
    final bool? ok = await _confirm('删除全部模型配置', '将删除所有 Provider 配置及其安全存储中的 Key。继续？');
    if (ok != true) return;
    final AppServices s = AppScope.of(context);
    for (final p in List.of(s.controller.providers)) {
      await s.controller.deleteProvider(p.id);
    }
    if (!mounted) return;
    _toast('已删除全部模型配置');
  }

  Future<bool?> _confirm(String title, String content) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确认')),
        ],
      ),
    );
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final AppServices s = AppScope.of(context);
    final double mb = _bytes / 1024 / 1024;
    return Scaffold(
      appBar: AppBar(title: const Text('存储与隐私')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenH),
        children: <Widget>[
          _tile(
            icon: Icons.cleaning_services_outlined,
            title: '清理工作副本 / 缓存',
            subtitle: '$_files 个工作副本 · ${mb.toStringAsFixed(2)} MB',
            onTap: _clearCache,
          ),
          const SizedBox(height: AppSpacing.x3),
          _retentionCard(s),
          const SizedBox(height: AppSpacing.x3),
          _tile(
            icon: Icons.delete_sweep_outlined,
            title: '删除全部历史作品',
            subtitle: '清空本地生成记录（不删相册图片）',
            onTap: _deleteAllWorks,
            danger: true,
          ),
          const SizedBox(height: AppSpacing.x3),
          _tile(
            icon: Icons.key_off_outlined,
            title: '删除全部模型配置',
            subtitle: '含安全存储中的 API Key',
            onTap: _deleteAllProviders,
            danger: true,
          ),
          const SizedBox(height: AppSpacing.x5),
          LsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.privacy_tip_outlined, size: 18, color: AppColors.accentCool),
                    const SizedBox(width: 6),
                    Text('图片上传说明', style: AppTypography.bodyStrong),
                  ],
                ),
                const SizedBox(height: AppSpacing.x2),
                Text(
                  '当你使用真实服务商修图时，所选图片与提示词会发送到你配置的第三方 API。'
                  'Lenscript 不会在未经你确认的情况下上传图片，也不负责第三方服务的数据保留政策。'
                  '原图始终保留不变。API Key 仅存于设备安全存储。',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.x3),
          Text('当前协议：${s.controller.defaultProvider?.protocolType.label ?? '未配置'}',
              style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
        ],
      ),
    );
  }

  Widget _retentionCard(AppServices s) {
    final int keep = s.controller.preferences.keepHistoryDays;
    const Map<int, String> options = <int, String>{
      0: '永久',
      7: '7 天',
      30: '30 天',
      90: '90 天',
      180: '180 天',
      365: '365 天',
    };
    return LsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.history_rounded, size: 20, color: AppColors.textSecondary),
              const SizedBox(width: AppSpacing.x3),
              Text('历史记录保留期限', style: AppTypography.bodyStrong),
            ],
          ),
          const SizedBox(height: AppSpacing.x2),
          Text('超过期限的生成记录会自动清理；只删除记录，不会删除相册中已保存的图片。',
              style: AppTypography.caption),
          const SizedBox(height: AppSpacing.x3),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.entries.map((MapEntry<int, String> e) {
              return ChoiceChip(
                label: Text(e.value),
                selected: keep == e.key,
                onSelected: (_) => _setKeepDays(e.key),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _tile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool danger = false,
  }) {
    return LsCard(
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: danger ? AppColors.error : AppColors.textSecondary),
          const SizedBox(width: AppSpacing.x3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title,
                    style: AppTypography.bodyStrong.copyWith(
                      color: danger ? AppColors.error : null,
                    )),
                const SizedBox(height: 2),
                Text(subtitle, style: AppTypography.caption),
              ],
            ),
          ),
          Icon(Icons.chevron_right, size: 18, color: AppColors.textTertiary),
        ],
      ),
    );
  }
}
