import '../../core/models/enums.dart';
import '../../core/models/generation_job.dart';
import '../../core/models/provider_profile.dart';
import '../../core/services/generation_queue.dart';

/// 传给生成页的任务请求（内存对象，不落库直到开始执行）。
class GenerationRequest {
  GenerationRequest({required this.job, required this.profile, this.existingItem});

  final GenerationJob job;
  final ProviderProfile profile;

  /// 从队列/作品页点进来时传入已经存在的排队任务，避免重复入队。
  final QueuedGeneration? existingItem;

  QueuedGeneration? _item;

  QueuedGeneration enqueue(GenerationQueueController queue) {
    if (_item != null) return _item!;
    final QueuedGeneration? existing = existingItem;
    if (existing != null) {
      // 打开详情前任务可能已完成并离开队列，继续使用已有结果。
      return _item = queue.itemByJobId(existing.job.jobId) ?? existing;
    }
    return _item = queue.enqueue(_buildItem(job));
  }

  QueuedGeneration retry(GenerationQueueController queue) {
    final QueuedGeneration item = enqueue(queue);
    if (queue.isQueued(item) ||
        (item.status != JobStatus.failed && item.status != JobStatus.cancelled)) {
      return item;
    }
    return _item = queue.enqueue(_buildItem(job));
  }

  QueuedGeneration _buildItem(GenerationJob initialJob) => QueuedGeneration(
    job: initialJob,
    profile: profile,
    label: '修图任务',
  );
}
