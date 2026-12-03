import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/models/enums.dart';
import '../../core/models/generation_job.dart';
import '../../core/services/generation_queue.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/ls_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/status_pill.dart';
import 'generation_failure_details.dart';
import 'generation_request.dart';

class GenerationPage extends StatefulWidget {
  const GenerationPage({super.key, required this.request});
  final GenerationRequest request;

  @override
  State<GenerationPage> createState() => _GenerationPageState();
}

class _GenerationPageState extends State<GenerationPage> {
  QueuedGeneration? _item;
  GenerationQueueController? _queue;
  Timer? _ticker;
  bool _resultNavigationScheduled = false;

  GenerationJob get _job => _item?.result ?? _item?.job ?? widget.request.job;
  JobStatus get _status => _item?.status ?? widget.request.job.status;
  bool get _done => _status.isTerminal;
  bool get _cancelling => !_done && (_item?.token.isCancelled ?? false);
  DateTime? get _retryAt => _item?.retryAt;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_queue != null) return;
    final GenerationQueueController queue = AppScope.of(context).queue;
    _queue = queue;
    queue.addListener(_onQueueChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _item = widget.request.enqueue(queue);
      if (_item != null) {
        queue.markViewing(_item!.job.jobId);
        _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
          if (!mounted) return;
          setState(() {});
          _maybeOpenResult();
        });
      }
      _onQueueChanged();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    final QueuedGeneration? item = _item;
    if (item != null) _queue?.clearViewing(item.job.jobId);
    _queue?.removeListener(_onQueueChanged);
    super.dispose();
  }

  void _onQueueChanged() {
    if (!mounted || _item == null) return;
    setState(() {});
    _maybeOpenResult();
  }

  /// 当前页面仍在前台时，成功后自动进入结果页。
  /// 若用户打开了队列弹窗或其他页面，等回到本页后由 ticker 再次尝试。
  void _maybeOpenResult() {
    if (!mounted || _resultNavigationScheduled) return;
    if (_status != JobStatus.succeeded) return;
    final String? resultPath = _job.resultLocalPath;
    if (resultPath == null || resultPath.isEmpty) return;
    final ModalRoute<dynamic>? route = ModalRoute.of(context);
    if (route?.isCurrent != true) return;
    _resultNavigationScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent != true) {
        _resultNavigationScheduled = false;
        return;
      }
      context.pushReplacement('/result/${_job.jobId}');
    });
  }

  void _cancel() {
    final QueuedGeneration? item = _item;
    if (item != null) _queue?.cancel(item);
  }

  void _retry() {
    final GenerationQueueController? queue = _queue;
    if (queue == null) return;
    _item = widget.request.retry(queue);
    if (_item != null) queue.markViewing(_item!.job.jobId);
    _resultNavigationScheduled = false;
    _onQueueChanged();
  }

  void _openOther(QueuedGeneration item) {
    if (!mounted) return;
    context.push(
      '/generation',
      extra: GenerationRequest(job: item.job, profile: item.profile, existingItem: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool failed = _status == JobStatus.failed || _status == JobStatus.cancelled;
    return PopScope(
      canPop: true,
      child: Scaffold(
        appBar: AppBar(
          title: Text(failed ? '任务详情' : _done ? '生成完成' : '生成中'),
          actions: <Widget>[
            if (!_done)
              TextButton(
                onPressed: _item == null || _cancelling ? null : _cancel,
                child: Text(_cancelling ? '正在取消…' : '取消'),
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenH, AppSpacing.x2, AppSpacing.screenH, AppSpacing.x8),
          children: <Widget>[
            _queueSummary(),
            _previewCard(),
            const SizedBox(height: AppSpacing.x4),
            _headline(),
            if (!failed) ...<Widget>[
              const SizedBox(height: AppSpacing.x2),
              _subtitle(),
            ],
            const SizedBox(height: AppSpacing.x4),
            if (!failed) ...<Widget>[
              _progressBar(),
              const SizedBox(height: AppSpacing.x4),
              _stepper(),
              const SizedBox(height: AppSpacing.x4),
              _queueList(),
              if (_job.isMock) const Padding(
                padding: EdgeInsets.only(top: AppSpacing.x2),
                child: MockBadge(),
              ),
              if (_done) ...<Widget>[
                const SizedBox(height: AppSpacing.x3),
                PrimaryButton(label: '查看结果', icon: Icons.image_outlined, onPressed: _maybeOpenResult),
                const SizedBox(height: AppSpacing.x3),
                SecondaryButton(
                  label: '返回首页',
                  icon: Icons.home_outlined,
                  expand: true,
                  onPressed: () => context.go('/home'),
                ),
              ] else ...<Widget>[
                const SizedBox(height: AppSpacing.x3),
                SecondaryButton(
                  label: '后台运行，返回首页',
                  icon: Icons.home_outlined,
                  expand: true,
                  onPressed: () => context.go('/home'),
                ),
                const SizedBox(height: AppSpacing.x2),
                Text(
                  '任务会继续在后台队列中执行；完成后可在右上角队列浮标或「作品」里查看。',
                  textAlign: TextAlign.center,
                  style: AppTypography.caption.copyWith(color: AppColors.textTertiary),
                ),
              ],
            ],
            if (failed) ...<Widget>[
              GenerationFailureDetails(job: _job, engineName: widget.request.profile.displayName),
              const SizedBox(height: AppSpacing.x4),
              PrimaryButton(label: '重试', icon: Icons.refresh_rounded, onPressed: _retry),
              const SizedBox(height: AppSpacing.x3),
              SecondaryButton(
                label: '返回编辑',
                icon: Icons.arrow_back_rounded,
                expand: true,
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/home');
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _queueSummary() {
    final GenerationQueueController? q = _queue;
    if (q == null || !q.isBusy || q.total <= 1) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.x3),
      child: LsCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x4, vertical: AppSpacing.x3),
        child: Row(
          children: <Widget>[
            Icon(Icons.layers_rounded, size: 20, color: AppColors.primary),
            const SizedBox(width: AppSpacing.x3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('队列 · 已结束 ${q.done}/${q.total}', style: AppTypography.bodyStrong),
                  const SizedBox(height: AppSpacing.x1),
                  Text(
                    '运行 ${q.running.length} 张 · 等待 ${q.pending.length} 张',
                    style: AppTypography.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _previewCard() {
    final int percent = (_stageFraction * 100).round().clamp(0, 100);
    return LsCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: AppRadius.allLarge,
        child: AspectRatio(
          aspectRatio: 16 / 10,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              AppImage(_job.sourceLocalPath, width: double.infinity),
              if (!_done)
                Container(
                  color: AppColors.scrim,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SizedBox(
                        width: 34,
                        height: 34,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: AppColors.primary,
                          value: _status == JobStatus.queued ? null : _stageFraction,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text('$percent%', style: AppTypography.bodyStrong.copyWith(color: Colors.white)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headline() {
    return Text(_headlineText, style: AppTypography.title.copyWith(fontSize: 21));
  }

  String get _headlineText {
    switch (_status) {
      case JobStatus.draft:
      case JobStatus.queued:
        return _retryAt == null ? '排队中' : '等待限流解除';
      case JobStatus.preprocessing:
        return '正在准备图片';
      case JobStatus.submitting:
        return '正在上传到模型';
      case JobStatus.waiting:
        return '模型正在生成';
      case JobStatus.succeeded:
        return '生成完成';
      case JobStatus.failed:
        return '生成失败';
      case JobStatus.cancelled:
        return '已取消';
    }
  }

  Widget _subtitle() {
    final String elapsed = _elapsedText();
    if (_cancelling) {
      return Text('正在结束本地等待。已提交的任务可能仍在服务商端运行。', style: AppTypography.caption);
    }
    if (_done && _status == JobStatus.succeeded) {
      return Text('结果已保存到作品中 · 总用时 $elapsed', style: AppTypography.caption);
    }
    if (_status == JobStatus.queued) {
      final DateTime? retryAt = _retryAt;
      if (retryAt != null) {
        final int milliseconds = retryAt.difference(DateTime.now()).inMilliseconds;
        final int seconds = (milliseconds / 1000).ceil();
        final String timing = seconds > 0 ? '最早 $seconds 秒后重试' : '等待引擎可用后重试';
        return Text('服务暂时限流 · $timing', style: AppTypography.caption);
      }
      return Text('引擎可用时自动开始 · 已等待 $elapsed', style: AppTypography.caption);
    }
    final profile = widget.request.profile;
    final String model = profile.modelId.trim();
    final String engine = model.isEmpty ? profile.displayName : '${profile.displayName}：$model';
    return Text('正在通过 $engine 生成 · 已用时 $elapsed · 请保持网络连接', style: AppTypography.caption);
  }

  String _elapsedText() {
    final DateTime start = _job.requestStartedAt ?? _job.createdAt;
    final DateTime end = _job.requestFinishedAt ?? DateTime.now();
    final Duration d = end.difference(start);
    final int seconds = d.inSeconds < 0 ? 0 : d.inSeconds;
    final String mm = (seconds ~/ 60).toString().padLeft(2, '0');
    final String ss = (seconds % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  Widget _progressBar() {
    final int percent = (_stageFraction * 100).round().clamp(0, 100);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            minHeight: 7,
            value: _status == JobStatus.queued ? null : _stageFraction,
            backgroundColor: AppColors.surfaceElevated,
            color: _status == JobStatus.failed ? AppColors.error : AppColors.primary,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Text(_stageLabel, style: AppTypography.caption.copyWith(color: AppColors.textSecondary)),
            const Spacer(),
            Text('$percent%', style: AppTypography.caption.copyWith(color: AppColors.primary)),
          ],
        ),
      ],
    );
  }

  String get _stageLabel {
    switch (_status) {
      case JobStatus.draft:
      case JobStatus.queued:
        return _retryAt == null ? '等待队列调度' : '等待自动重试';
      case JobStatus.preprocessing:
        return '准备上传副本';
      case JobStatus.submitting:
        return '上传图片与提示词';
      case JobStatus.waiting:
        return '模型生成中';
      case JobStatus.succeeded:
        return '保存结果';
      case JobStatus.failed:
        return '生成失败';
      case JobStatus.cancelled:
        return '已取消';
    }
  }

  double get _stageFraction {
    switch (_status) {
      case JobStatus.draft:
      case JobStatus.queued:
        return 0.08;
      case JobStatus.preprocessing:
        return 0.22;
      case JobStatus.submitting:
        return 0.45;
      case JobStatus.waiting:
        return 0.72;
      case JobStatus.succeeded:
        return 1.0;
      case JobStatus.failed:
      case JobStatus.cancelled:
        return 0.0;
    }
  }

  Widget _stepper() {
    final List<_StepDef> steps = <_StepDef>[
      const _StepDef('准备图片', '校验格式、生成上传副本', Icons.image_outlined),
      const _StepDef('上传图片', '把照片与提示词发送给模型', Icons.cloud_upload_outlined),
      const _StepDef('模型生成', '模型理解提示词并重绘画⾯', Icons.auto_awesome_outlined),
      const _StepDef('保存结果', '下载结果并写入作品', Icons.save_alt_rounded),
    ];
    final int current = _stageIndex(_status);
    return Column(
      children: List<Widget>.generate(steps.length, (int i) {
        final bool done = _status == JobStatus.succeeded || i < current;
        final bool active = !done && i == current;
        final _StepDef step = steps[i];
        final Color color = done
            ? AppColors.success
            : active
                ? AppColors.primary
                : AppColors.textTertiary;
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                width: 28,
                child: Column(
                  children: <Widget>[
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done
                            ? AppColors.success.withValues(alpha: 0.16)
                            : active
                                ? AppColors.primary.withValues(alpha: 0.16)
                                : AppColors.surface,
                        border: Border.all(color: color),
                      ),
                      child: Icon(
                        done
                            ? Icons.check_rounded
                            : active
                                ? Icons.circle
                                : Icons.circle_outlined,
                        size: active ? 9 : 13,
                        color: color,
                      ),
                    ),
                    if (i != steps.length - 1)
                      Expanded(
                        child: Container(
                          width: 2,
                          margin: const EdgeInsets.symmetric(vertical: 3),
                          color: done ? AppColors.success.withValues(alpha: 0.4) : AppColors.divider,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.x3),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: i == steps.length - 1 ? 0 : AppSpacing.x3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(step.icon, size: 16, color: color),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              step.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body.copyWith(
                                color: done || active ? AppColors.textPrimary : AppColors.textTertiary,
                                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (active) ...<Widget>[
                            const SizedBox(width: 8),
                            StatusPill(label: '进行中', color: AppColors.primary),
                          ] else if (done) ...<Widget>[
                            const SizedBox(width: 8),
                            Icon(Icons.check_rounded, size: 14, color: AppColors.success),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        step.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(
                          color: done || active ? AppColors.textSecondary : AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _queueList() {
    final GenerationQueueController? q = _queue;
    if (q == null) return const SizedBox.shrink();
    final List<QueuedGeneration> items = q.activeItems
        .where((QueuedGeneration item) => item.job.jobId != _job.jobId)
        .toList(growable: false);
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('队列中的其他任务', style: AppTypography.bodyStrong),
        const SizedBox(height: AppSpacing.x2),
        LsCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: List<Widget>.generate(items.length, (int i) {
              final QueuedGeneration item = items[i];
              final String status = item.retryAt == null ? item.status.label : '限流等待 · 将自动重试';
              return Column(
                children: <Widget>[
                  if (i > 0) Divider(height: 1, color: AppColors.divider),
                  ListTile(
                    onTap: () => _openOther(item),
                    leading: ClipRRect(
                      borderRadius: AppRadius.allSmall,
                      child: AppImage(item.job.sourceLocalPath, width: 40, height: 40),
                    ),
                    title: Text(item.label ?? '修图任务', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(status),
                    trailing: Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
                  ),
                ],
              );
            }),
          ),
        ),
        const SizedBox(height: AppSpacing.x3),
      ],
    );
  }

  int _stageIndex(JobStatus status) {
    switch (status) {
      case JobStatus.draft:
      case JobStatus.queued:
      case JobStatus.preprocessing:
        return 0;
      case JobStatus.submitting:
        return 1;
      case JobStatus.waiting:
        return 2;
      case JobStatus.succeeded:
        return 4;
      default:
        return 0;
    }
  }
}

class _StepDef {
  const _StepDef(this.title, this.subtitle, this.icon);
  final String title;
  final String subtitle;
  final IconData icon;
}
