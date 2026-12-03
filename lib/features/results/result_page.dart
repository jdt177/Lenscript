import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/media/image_import_service.dart';
import '../../core/models/enums.dart';
import '../../core/models/generation_job.dart';
import '../../core/models/skill.dart';
import '../../core/services/reedit_source.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/before_after_slider.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/fullscreen_image_viewer.dart';
import '../../core/widgets/ls_card.dart';
import '../../core/widgets/status_pill.dart';

class ResultPage extends StatefulWidget {
  const ResultPage({super.key, required this.jobId});
  final String jobId;

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {
  Future<GenerationJob?>? _future;
  bool _compare = true;

  ({int width, int height})? _sourceSize;
  ({int width, int height})? _resultSize;

  double get _aspect => _previewAspect(_resultSize);

  static double _previewAspect(({int width, int height})? size) =>
      size == null ? 4 / 5 : (size.width / size.height).clamp(0.45, 2.6).toDouble();

  bool get _differentAspect {
    final source = _sourceSize;
    final result = _resultSize;
    if (source == null || result == null) return false;
    final int expected = source.width * result.height;
    final int actual = result.width * source.height;
    return (actual - expected).abs() / expected > 0.01;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_future == null) {
      final history = AppScope.of(context).historyRepo;
      _future = () async {
        final GenerationJob? job = await history.getById(widget.jobId);
        final String? path = job?.resultLocalPath;
        if (job != null && path != null && path.isNotEmpty) {
          final (source, result) = await (
            _readDimensions(job.sourceLocalPath),
            _readDimensions(path),
          ).wait;
          _sourceSize = source;
          _resultSize = result;
        }
        return job;
      }();
    }
  }

  Future<({int width, int height})?> _readDimensions(String path) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    try {
      buffer = await ui.ImmutableBuffer.fromFilePath(path);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      return (width: descriptor.width, height: descriptor.height);
    } catch (_) {
      return null;
    } finally {
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  Future<void> _save(GenerationJob job) async {
    final AppServices s = AppScope.of(context);
    try {
      final String msg = await s.gallerySaver.save(job.resultLocalPath!);
      _toast(msg);
    } catch (e) {
      _toast('$e');
    }
  }

  Future<void> _share(GenerationJob job) async {
    final AppServices s = AppScope.of(context);
    try {
      await s.shareService.shareImage(job.resultLocalPath!,
          text: '用 Lenscript 完成了一张 AI 修图');
    } catch (e) {
      _toast('分享失败：$e');
    }
  }

  Future<void> _copyPrompt(GenerationJob job) async {
    await Clipboard.setData(ClipboardData(text: job.resolvedPrompt));
    _toast('提示词已复制');
  }

  Future<void> _reedit(GenerationJob job) async {
    final AppServices s = AppScope.of(context);
    final Skill? skill = job.selectedSkillId != null
        ? await s.skillRepo.byId(job.selectedSkillId!)
        : null;
    // 重新编辑必须回到本次任务的原始输入图，而不是用 AI 生成结果继续叠加。
    // 如果这张图本身是上一次「重新编辑」的产物，沿 parentJobId 找到最初的源图。
    final GenerationJob root = await resolveReeditSource(
      job,
      load: s.historyRepo.getById,
    );
    final List<String> sourcePaths =
        root.inputImagePaths.where((String p) => p.isNotEmpty).toList();
    if (sourcePaths.isEmpty) {
      _toast('原图已被清理，无法重新编辑');
      return;
    }
    final List<ImportedImage> images = <ImportedImage>[];
    try {
      for (final String sourcePath in sourcePaths) {
        images.add(await s.imageImport.describeFile(sourcePath));
      }
    } catch (_) {
      _toast('原图已被清理，无法重新编辑');
      return;
    }
    s.draft.seedFromImages(
      images: images,
      prompt: job.resolvedPrompt,
      skill: skill,
      parentJobId: job.jobId,
    );
    if (!mounted) return;
    context.push('/editor');
  }

  Future<void> _delete(GenerationJob job) async {
    final AppServices s = AppScope.of(context);
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除该结果'),
        content: const Text('将删除本次生成的结果记录（不影响原图）。确定删除？'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('删除')),
        ],
      ),
    );
    if (ok == true) {
      await s.historyRepo.delete(job.jobId);
      if (!mounted) return;
      _toast('已删除该结果');
      context.pop();
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('修图结果'),
        actions: <Widget>[
          FutureBuilder<GenerationJob?>(
            future: _future,
            builder: (context, snap) {
              if (snap.data == null) return const SizedBox.shrink();
              return IconButton(
                tooltip: '删除',
                onPressed: () => _delete(snap.data!),
                icon: const Icon(Icons.delete_outline_rounded),
              );
            },
          ),
        ],
      ),
      body: FutureBuilder<GenerationJob?>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final GenerationJob? job = snapshot.data;
          if (job == null || job.resultLocalPath == null || _resultSize == null) {
            return EmptyState(
              icon: Icons.image_not_supported_outlined,
              title: '结果不存在或已被删除',
              actionLabel: '返回',
              onAction: () => context.pop(),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.screenH),
            children: <Widget>[
              _viewToggle(),
              const SizedBox(height: AppSpacing.x3),
              _compare
                  ? _comparison(job)
                  : GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => FullscreenImageViewer(
                            path: job.resultLocalPath!,
                            title: '单图查看',
                          ),
                        ),
                      ),
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: AspectRatio(
                              aspectRatio: _aspect,
                              child: AppImage(job.resultLocalPath, width: double.infinity,
                                  fit: BoxFit.contain),
                            ),
                          ),
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppColors.scrim,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(Icons.open_in_full_rounded, size: 14, color: Colors.white),
                                  SizedBox(width: 4),
                                  Text('点击查看大图 · 双指缩放',
                                      style: TextStyle(color: Colors.white, fontSize: 12)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
              const SizedBox(height: AppSpacing.x3),
              if (job.isMock) const Align(alignment: Alignment.centerLeft, child: MockBadge()),
              const SizedBox(height: AppSpacing.x4),
              Row(
                children: <Widget>[
                  Expanded(child: _action(Icons.download_rounded, '保存到相册', () => _save(job))),
                  Expanded(child: _action(Icons.edit_outlined, '重新编辑', () => _reedit(job))),
                  Expanded(child: _action(Icons.copy_rounded, '复制提示词', () => _copyPrompt(job))),
                  Expanded(child: _action(Icons.ios_share_rounded, '分享', () => _share(job))),
                ],
              ),
              const SizedBox(height: AppSpacing.x5),
              _infoCard(job),
            ],
          );
        },
      ),
    );
  }

  Widget _comparison(GenerationJob job) {
    Widget preview(String path) => AppImage(path, width: double.infinity, fit: BoxFit.contain);
    final String afterLabel = job.adapterProtocol == 'local_enhance'
        ? '本地调整后'
        : (job.isMock ? 'Mock 示意' : 'AI 修图后');
    if (_differentAspect || _sourceSize == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(_sourceSize == null ? '原图副本不可用' : '原图和成图画幅不同，以下显示完整画面。',
              style: AppTypography.caption.copyWith(color: AppColors.textSecondary)),
          if (_sourceSize != null) ...<Widget>[
            const SizedBox(height: AppSpacing.x2),
            Text('原图 · ${_formatSize(_sourceSize)}', style: AppTypography.bodyStrong),
            const SizedBox(height: AppSpacing.x1),
            AspectRatio(aspectRatio: _previewAspect(_sourceSize), child: preview(job.sourceLocalPath)),
          ],
          const SizedBox(height: AppSpacing.x3),
          Text('$afterLabel · ${_formatSize(_resultSize)}', style: AppTypography.bodyStrong),
          const SizedBox(height: AppSpacing.x1),
          AspectRatio(aspectRatio: _aspect, child: preview(job.resultLocalPath!)),
        ],
      );
    }
    return AspectRatio(
      aspectRatio: _aspect,
      child: BeforeAfterSlider(
        before: ColoredBox(color: AppColors.surface, child: preview(job.sourceLocalPath)),
        after: ColoredBox(color: AppColors.surface, child: preview(job.resultLocalPath!)),
        afterLabel: afterLabel,
      ),
    );
  }

  static String _formatSize(({int width, int height})? size) =>
      size == null ? '—' : '${size.width} × ${size.height}';

  Widget _viewToggle() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: <Widget>[
          _toggleItem(_differentAspect || _sourceSize == null ? '全图对比' : '拖动对比', _compare, () => setState(() => _compare = true)),
          _toggleItem('单图查看', !_compare, () => setState(() => _compare = false)),
        ],
      ),
    );
  }

  Widget _toggleItem(String label, bool active, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AppColors.surfaceElevated : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: AppTypography.body.copyWith(
              color: active ? AppColors.textPrimary : AppColors.textTertiary,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.allMedium,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        child: Column(
          children: <Widget>[
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: AppRadius.allMedium,
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Icon(icon, color: AppColors.textPrimary, size: 20),
            ),
            const SizedBox(height: 6),
            Text(label, style: AppTypography.caption),
          ],
        ),
      ),
    );
  }

  Widget _infoCard(GenerationJob job) {
    return LsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('本次信息', style: AppTypography.bodyStrong),
          const SizedBox(height: AppSpacing.x3),
          _infoRow('模型', job.modelId.isEmpty ? '—' : job.modelId),
          _infoRow('协议', job.adapterProtocol),
          _infoRow('生成时间', _fmt(job.createdAt)),
          _infoRow('状态', job.status.label),
          if (_sourceSize != null) _infoRow('原图尺寸', _formatSize(_sourceSize)),
          if (_resultSize != null) _infoRow('成图尺寸', _formatSize(_resultSize)),
          Divider(height: AppSpacing.x4, color: AppColors.divider),
          Text('提示词', style: AppTypography.caption.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Text(job.resolvedPrompt, style: AppTypography.body),
        ],
      ),
    );
  }

  Widget _infoRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(width: 72, child: Text(k, style: AppTypography.caption)),
          Expanded(child: Text(v, style: AppTypography.caption.copyWith(color: AppColors.textPrimary))),
        ],
      ),
    );
  }

  String _fmt(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }
}
