import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/navigation_keys.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../features/generation/generation_request.dart';
import '../models/enums.dart';
import '../services/generation_queue.dart';
import 'app_image.dart';

/// 显示本轮队列的结束数量，点开查看每张图的处理状态。
class GenerationQueueBadge extends StatelessWidget {
  const GenerationQueueBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final AppServices s = AppScope.of(context);
    return ListenableBuilder(
      listenable: s.queue,
      builder: (BuildContext context, _) {
        final GenerationQueueController q = s.queue;
        if (!q.isBusy) return const SizedBox.shrink();
        return Material(
          color: AppColors.surfaceElevated,
          elevation: 6,
          borderRadius: AppRadius.allExtraLarge,
          child: InkWell(
            borderRadius: AppRadius.allExtraLarge,
            onTap: () => _showQueueSheet(s),
            child: Container(
              constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppColors.primary),
                  ),
                  const SizedBox(width: AppSpacing.x2),
                  Text('队列 ${q.done}/${q.total}', style: AppTypography.caption),
                  const SizedBox(width: 4),
                  Icon(Icons.list_alt_rounded,
                      size: 16, color: AppColors.textSecondary),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _openGeneration(BuildContext context, AppServices s, QueuedGeneration item) {
    final GenerationQueueController q = s.queue;
    final bool alreadyViewing = q.viewingJobId == item.job.jobId;
    Navigator.of(context).pop();
    if (alreadyViewing) return;
    final BuildContext? navContext = rootNavigatorKey.currentContext;
    if (navContext == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      GoRouter.of(navContext).push(
        '/generation',
        extra: GenerationRequest(job: item.job, profile: item.profile, existingItem: item),
      );
    });
  }

  void _showQueueSheet(AppServices s) {
    final BuildContext? navContext = rootNavigatorKey.currentContext;
    if (navContext == null) return;
    showModalBottomSheet<void>(
      context: navContext,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext ctx) => SafeArea(
        child: ListenableBuilder(
          listenable: s.queue,
          builder: (BuildContext ctx, _) {
            final GenerationQueueController q = s.queue;
            final List<QueuedGeneration> items = q.activeItems;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.x5, AppSpacing.x1, AppSpacing.x5, AppSpacing.x2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('生成队列', style: AppTypography.section),
                      if (q.isBusy)
                        Text(
                          '运行 ${q.running.length} · 等待 ${q.pending.length} · 已结束 ${q.done}/${q.total}',
                          style: AppTypography.caption,
                        ),
                    ],
                  ),
                ),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(
                        AppSpacing.x5, AppSpacing.x2, AppSpacing.x5, AppSpacing.x8),
                    child: Text('队列已空，去「作品」查看生成结果。',
                        style: AppTypography.caption),
                  )
                else
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.5),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: items.length,
                      itemBuilder: (BuildContext _, int i) {
                        final QueuedGeneration item = items[i];
                        final bool running = q.running.contains(item);
                        final String status = item.retryAt == null
                            ? item.status.label
                            : '限流等待 · 将自动重试';
                        return ListTile(
                          onTap: () => _openGeneration(ctx, s, item),
                          leading: ClipRRect(
                            borderRadius: AppRadius.allSmall,
                            child: AppImage(item.job.sourceLocalPath,
                                width: 44, height: 44),
                          ),
                          title: Text(item.label ?? '修图任务',
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(status),
                          trailing: running
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.chevron_right_rounded),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: AppSpacing.x2),
              ],
            );
          },
        ),
      ),
    );
  }
}
