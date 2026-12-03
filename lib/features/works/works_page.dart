import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/models/enums.dart';
import '../../core/models/generation_job.dart';
import '../../core/models/skill.dart';
import '../../core/services/generation_queue.dart';
import '../../core/widgets/app_image.dart';
import '../generation/generation_request.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ls_card.dart';
import '../../core/widgets/status_pill.dart';

class WorksPage extends StatefulWidget {
  const WorksPage({super.key});

  @override
  State<WorksPage> createState() => _WorksPageState();
}

class _WorksPageState extends State<WorksPage> {
  List<GenerationJob> _jobs = <GenerationJob>[];
  Map<String, String> _skillNames = <String, String>{};
  bool _loading = true;
  bool _started = false;
  String _query = '';
  bool _selectMode = false;
  final Set<String> _selected = <String>{};
  final Set<String> _hidden = <String>{};
  List<String> _visibleIds = <String>[];
  GenerationQueueController? _queue;
  bool _listening = false;
  int _lastQueueDone = 0;
  Timer? _historyRefresh;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load(showLoading: true);
    }
    _queue ??= AppScope.of(context).queue;
    if (!_listening) {
      _lastQueueDone = _queue!.done;
      _queue!.addListener(_onQueueChanged);
      _listening = true;
    }
  }

  @override
  void dispose() {
    if (_listening) _queue?.removeListener(_onQueueChanged);
    _historyRefresh?.cancel();
    super.dispose();
  }

  void _onQueueChanged() {
    if (!mounted) return;
    setState(() {});
    final int done = _queue!.done;
    if (done == _lastQueueDone) return;
    _lastQueueDone = done;
    _historyRefresh?.cancel();
    _historyRefresh = Timer(const Duration(milliseconds: 120), () => _load());
  }

  Future<void> _load({bool showLoading = false}) async {
    final AppServices s = AppScope.of(context);
    if (showLoading && mounted) setState(() => _loading = true);
    try {
      final List<GenerationJob> jobs = await s.historyRepo.all(limit: 100000);
      final List<Skill> skills = await s.skillRepo.loadSkills();
      if (!mounted) return;
      setState(() {
        _jobs = jobs.where((GenerationJob j) => !_hidden.contains(j.jobId)).toList();
        _skillNames = <String, String>{for (final Skill sk in skills) sk.id: sk.title};
        _loading = false;
        _selected.removeWhere((String id) => !jobs.any((GenerationJob j) => j.jobId == id));
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool?> _confirm(String title, String content) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('删除')),
        ],
      ),
    );
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  void _enterSelect(String jobId) {
    setState(() {
      _selectMode = true;
      _selected.add(jobId);
    });
  }

  void _toggle(String jobId) {
    setState(() {
      if (!_selected.remove(jobId)) _selected.add(jobId);
    });
  }

  void _selectAll() {
    if (_selected.length == _visibleIds.length) {
      setState(() => _selected.clear());
    } else {
      setState(() => _selected
        ..clear()
        ..addAll(_visibleIds));
    }
  }

  void _exitSelect() {
    setState(() {
      _selectMode = false;
      _selected.clear();
    });
  }

  Future<void> _deleteSelected() async {
    if (_selected.isEmpty) return;
    final bool? ok = await _confirm(
      '删除所选 ${_selected.length} 条记录',
      '只删除本地生成记录，不会删除相册中已保存的图片。此操作不可恢复。',
    );
    if (ok != true) return;
    final AppServices s = AppScope.of(context);
    final Set<String> ids = Set<String>.from(_selected);
    _hidden.addAll(ids);
    final int n = await s.historyRepo.deleteMany(ids);
    _hidden.removeAll(ids);
    if (!mounted) return;
    setState(() {
      _jobs.removeWhere((GenerationJob j) => ids.contains(j.jobId));
      _selectMode = false;
      _selected.clear();
    });
    _toast('已删除 $n 条记录');
  }

  Future<bool> _swipeDelete(GenerationJob job) async {
    final bool? ok = await _confirm(
      '删除这条记录',
      '只删除本地生成记录，不会删除相册中已保存的图片。',
    );
    return ok == true;
  }

  Future<void> _doDismiss(GenerationJob job) async {
    // 先同步从本地列表移除并标记隐藏，避免 Dismissible 残留或被队列刷新重新加回。
    _hidden.add(job.jobId);
    setState(() => _jobs.removeWhere((GenerationJob j) => j.jobId == job.jobId));
    _toast('已删除 1 条记录');
    final AppServices s = AppScope.of(context);
    await s.historyRepo.delete(job.jobId);
    _hidden.remove(job.jobId);
  }

  void _openGeneration(QueuedGeneration item) {
    context.push(
      '/generation',
      extra: GenerationRequest(job: item.job, profile: item.profile, existingItem: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String title = _selectMode
        ? '已选 ${_selected.length} 项'
        : '我的作品';
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: _selectMode
            ? <Widget>[
                TextButton(
                  onPressed: _selectAll,
                  child: Text(_selected.length == _visibleIds.length ? '取消全选' : '全选'),
                ),
                TextButton(
                  onPressed: _selected.isEmpty ? null : _deleteSelected,
                  child: const Text('删除'),
                ),
                TextButton(onPressed: _exitSelect, child: const Text('完成')),
              ]
            : <Widget>[
                IconButton(
                  onPressed: () => setState(() => _selectMode = true),
                  icon: const Icon(Icons.checklist_rounded),
                  tooltip: '批量管理',
                ),
                IconButton(
                  onPressed: () => _load(showLoading: true),
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: '刷新',
                ),
              ],
      ),
      body: _loading && _jobs.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _buildBody(),
    );
  }

  Widget _buildBody() {
    // 作品列表要包含队列中尚未落库/正在处理的任务，才能点进生成页查看进度。
    final List<QueuedGeneration> active =
        _queue?.activeItems ?? const <QueuedGeneration>[];
    final Map<String, GenerationJob> merged = <String, GenerationJob>{};
    for (final QueuedGeneration item in active) {
      merged[item.job.jobId] = item.result ?? item.job.copyWith(status: item.status);
    }
    for (final GenerationJob job in _jobs) {
      merged.putIfAbsent(job.jobId, () => job);
    }
    final List<GenerationJob> allJobs = merged.values.toList()
      ..sort((GenerationJob a, GenerationJob b) => b.createdAt.compareTo(a.createdAt));
    final List<GenerationJob> jobs = allJobs
        .where((GenerationJob j) =>
            _query.isEmpty ||
            j.resolvedPrompt.contains(_query) ||
            (_skillNames[j.selectedSkillId] ?? '').contains(_query))
        .toList();
    _visibleIds = jobs.map((GenerationJob j) => j.jobId).toList();
    if (allJobs.isEmpty) {
      return EmptyState(
        icon: Icons.collections_outlined,
        title: '还没有作品',
        message: '完成的修图会保存在这里，随时回看与再次编辑',
        actionLabel: '开始修图',
        onAction: () => context.push('/pick'),
      );
    }
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenH, AppSpacing.x1, AppSpacing.screenH, AppSpacing.x2),
          child: TextField(
            onChanged: (v) => setState(() => _query = v.trim()),
            decoration: const InputDecoration(
              hintText: '搜索提示词或技能',
              prefixIcon: Icon(Icons.search_rounded, size: 20),
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH, AppSpacing.x2, AppSpacing.screenH, AppSpacing.x8),
            itemCount: jobs.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.x3),
            itemBuilder: (context, i) => _row(jobs[i]),
          ),
        ),
      ],
    );
  }

  Widget _row(GenerationJob job) {
    final QueuedGeneration? activeItem = _queue?.itemByJobId(job.jobId);
    final JobStatus status = activeItem?.status ?? job.status;
    final bool active = activeItem != null && !status.isTerminal;
    final bool ok = status == JobStatus.succeeded && job.resultLocalPath != null;
    final bool failed = status == JobStatus.failed || status == JobStatus.cancelled;
    final String skillName = _skillNames[job.selectedSkillId] ?? '自定义提示词';
    final bool selected = _selected.contains(job.jobId);

    void openDetail() {
      if (failed) {
        context.push('/failure/${Uri.encodeComponent(job.jobId)}', extra: job);
      } else if (active) {
        _openGeneration(activeItem);
      } else if (ok) {
        context.push('/result/${job.jobId}');
      }
    }

    final Widget thumb = ClipRRect(
      borderRadius: AppRadius.allMedium,
      child: SizedBox(
        width: 68,
        height: 68,
        child: ok
            ? AppImage(job.resultLocalPath, width: 68, height: 68)
            : active
                ? Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      AppImage(job.sourceLocalPath, width: 68, height: 68),
                      Container(color: AppColors.scrim),
                      const Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ],
                  )
                : Container(
                    color: AppColors.surfaceElevated,
                    child: Icon(
                      failed ? Icons.error_outline_rounded : Icons.hourglass_empty_rounded,
                      color: AppColors.textTertiary,
                    ),
                  ),
      ),
    );

    final Widget card = LsCard(
      padding: const EdgeInsets.all(AppSpacing.x3),
      onTap: _selectMode ? () => _toggle(job.jobId) : openDetail,
      child: Row(
        children: <Widget>[
          if (_selectMode)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Checkbox(
                value: selected,
                onChanged: (_) => _toggle(job.jobId),
                visualDensity: VisualDensity.compact,
              ),
            ),
          thumb,
          const SizedBox(width: AppSpacing.x3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(skillName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyStrong),
                    ),
                    const SizedBox(width: 6),
                    StatusPill(
                      label: activeItem?.retryAt == null ? status.label : '限流等待',
                      color: active
                          ? AppColors.primary
                          : ok
                              ? AppColors.success
                              : failed
                                  ? AppColors.error
                                  : AppColors.textTertiary,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  job.resolvedPrompt,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption,
                ),
                const SizedBox(height: 4),
                Text(_fmt(job.createdAt),
                    style: AppTypography.caption
                        .copyWith(color: AppColors.textTertiary, fontSize: 11)),
                if (failed && !_selectMode) ...<Widget>[
                  const SizedBox(height: AppSpacing.x1),
                  Text(
                    status == JobStatus.cancelled ? '查看取消详情' : '查看失败详情',
                    style: AppTypography.caption.copyWith(color: AppColors.primary),
                  ),
                ],
              ],
            ),
          ),
          if ((active || failed) && !_selectMode)
            Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary)
          else if (ok && !_selectMode)
            IconButton(
              tooltip: '再次修图',
              onPressed: () async {
                final AppServices s = AppScope.of(context);
                final Skill? skill = job.selectedSkillId != null
                    ? await s.skillRepo.byId(job.selectedSkillId!)
                    : null;
                final img = await s.imageImport.describeFile(job.sourceLocalPath);
                s.draft.seedFromResult(
                    result: img,
                    prompt: job.resolvedPrompt,
                    skill: skill,
                    parentJobId: job.jobId);
                if (!mounted) return;
                context.push('/editor');
              },
              icon: Icon(Icons.refresh_rounded, color: AppColors.textSecondary),
            ),
        ],
      ),
    );

    if (_selectMode) {
      return GestureDetector(onTap: () => _toggle(job.jobId), child: card);
    }

    return Dismissible(
      key: ValueKey<String>('work_${job.jobId}'),
      direction: active ? DismissDirection.none : DismissDirection.endToStart,
      confirmDismiss: (_) => _swipeDelete(job),
      onDismissed: (_) => _doDismiss(job),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: AppColors.error,
          borderRadius: AppRadius.allLarge,
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.delete_outline_rounded, color: Colors.white),
            SizedBox(height: 2),
            Text('删除', style: TextStyle(color: Colors.white, fontSize: 12)),
          ],
        ),
      ),
      child: GestureDetector(
        onLongPress: () => _enterSelect(job.jobId),
        child: card,
      ),
    );
  }

  String _fmt(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }
}
