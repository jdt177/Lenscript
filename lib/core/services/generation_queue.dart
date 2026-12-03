import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/enums.dart';
import '../models/generation_job.dart';
import '../models/provider_profile.dart';
import '../providers/image_edit_adapter.dart';
import 'generation_service.dart';
import 'generation_throttle.dart';

/// 队列中的一条生成任务。
class QueuedGeneration {
  QueuedGeneration({required this.job, required this.profile, this.label});

  final GenerationJob job;
  final ProviderProfile profile;
  final String? label;
  late final GenerationEngine _engine = generationEngine(profile, job);

  JobStatus status = JobStatus.queued;
  late final CancelToken token = CancelToken(
    beforeSubmission: () async {
      await _beforeSubmission?.call();
    },
  );
  GenerationJob? result;

  DateTime? get retryAt => _retryingWith?.nextSubmissionAt;
  int get retryCount => _retryCount;

  int _retryCount = 0;
  DateTime? _retryDeadline;
  GenerationJob? _deferredResult;
  GenerationThrottle? _retryingWith;
  Future<void> Function()? _beforeSubmission;
  bool _settling = false;
}

class _RunningAttempt {
  _RunningAttempt(this.throttle) : submissionEpoch = throttle.epoch;

  final GenerationThrottle throttle;
  int submissionEpoch;
  bool submitted = false;
  bool rateLimitPending = false;
  Completer<void>? submissionPermit;
}

/// 应用进程内的生成队列。并发上限和服务端点限额在这一处统一调度。
class GenerationQueueController extends ChangeNotifier {
  GenerationQueueController({
    required this.generationService,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const int maxConcurrent = 10;
  static const int maxBatchSize = 10;
  static const int _maxRetries = 3;
  static const Duration _retryBudget = Duration(minutes: 2);

  final GenerationService generationService;
  final DateTime Function() _now;
  final List<QueuedGeneration> _pending = <QueuedGeneration>[];
  final Map<QueuedGeneration, _RunningAttempt> _running = {};
  final Map<GenerationEngine, GenerationThrottle> _throttles = {};
  Timer? _timer;
  bool _pumping = false;
  bool _disposed = false;
  int _total = 0;
  int _done = 0;

  bool get isBusy => _running.isNotEmpty || _pending.isNotEmpty;
  int get total => _total;
  int get done => _done;
  QueuedGeneration? get current => _running.keys.firstOrNull;
  List<QueuedGeneration> get running =>
      List<QueuedGeneration>.unmodifiable(_running.keys);
  List<QueuedGeneration> get pending =>
      List<QueuedGeneration>.unmodifiable(_pending);

  /// 当前页面正在查看的任务 jobId（用于队列面板避免重复打开同一任务）。
  String? viewingJobId;

  void markViewing(String jobId) => viewingJobId = jobId;

  void clearViewing(String jobId) {
    if (viewingJobId == jobId) viewingJobId = null;
  }

  /// 按 jobId 找当前活跃任务（正在处理或排队中），找不到返回 null。
  QueuedGeneration? itemByJobId(String jobId) {
    for (final QueuedGeneration item in activeItems) {
      if (item.job.jobId == jobId) return item;
    }
    return null;
  }

  /// 正在处理的序号（1-based）。
  int get currentIndex => (_done + 1).clamp(1, _total == 0 ? 1 : _total);

  String get progressLabel => isBusy ? '$currentIndex/$_total' : '';

  List<QueuedGeneration> get activeItems => <QueuedGeneration>[
    ..._running.keys,
    ..._pending,
  ];

  QueuedGeneration enqueue(QueuedGeneration item) {
    final QueuedGeneration? existing = itemByJobId(item.job.jobId);
    if (existing != null) return existing;
    enqueueBatch(<QueuedGeneration>[item]);
    return item;
  }

  void enqueueBatch(List<QueuedGeneration> batch) {
    if (batch.length > maxBatchSize) {
      throw ArgumentError.value(
        batch.length,
        'batch.length',
        '每批最多 $maxBatchSize 张',
      );
    }
    final Set<String> activeIds = activeItems
        .map((item) => item.job.jobId)
        .toSet();
    final List<QueuedGeneration> added = batch.where((item) {
      return item.status == JobStatus.queued &&
          !item.token.isCancelled &&
          activeIds.add(item.job.jobId);
    }).toList();
    if (added.isEmpty) return;
    _pending.addAll(added);
    _total += added.length;
    _pump();
    _notify();
  }

  /// 排队中的任务立即停止等待。活跃任务由执行结果确认取消状态。
  void cancel(QueuedGeneration item) {
    if (_cancel(item)) {
      _notify();
      _pump();
    }
  }

  bool _cancel(QueuedGeneration item) {
    if (!isQueued(item) || item.token.isCancelled) return false;
    item.token.cancel();
    if (_running.containsKey(item) || item._settling) return true;

    final GenerationJob? deferred = item._deferredResult;
    if (deferred != null) {
      unawaited(_settleDeferred(item, _cancelled(deferred)));
    } else {
      _pending.remove(item);
      _finish(item, _cancelled(item.job));
      _total--;
    }
    return true;
  }

  bool isQueued(QueuedGeneration item) =>
      _running.containsKey(item) || _pending.contains(item);

  void cancelAll() {
    for (final QueuedGeneration item in activeItems) {
      _cancel(item);
    }
    _notify();
    _pump();
  }

  GenerationThrottle _throttleFor(QueuedGeneration item) =>
      _throttles.putIfAbsent(
        item._engine,
        () => GenerationThrottle(item._engine, maxConcurrent),
      );

  void _pump() {
    if (_disposed) return;
    if (_pumping) {
      scheduleMicrotask(_pump);
      return;
    }
    _pumping = true;
    _timer?.cancel();
    _timer = null;
    try {
      final DateTime now = _now();
      DateTime? wakeAt;
      bool changed = false;
      void wakeAtEarliest(DateTime time) {
        final DateTime? scheduled = wakeAt;
        if (scheduled == null || time.isBefore(scheduled)) wakeAt = time;
      }

      // 各适配器在真正发出请求前领取许可，包含已经开始图片预处理的任务。
      for (final MapEntry<QueuedGeneration, _RunningAttempt> entry
          in _running.entries) {
        final _RunningAttempt attempt = entry.value;
        final Completer<void>? permit = attempt.submissionPermit;
        if (permit == null) continue;
        final QueuedGeneration item = entry.key;
        final GenerationThrottle throttle = attempt.throttle;
        final DateTime? availableAt = throttle.nextSubmissionAt;
        final DateTime? deadline = item._retryDeadline;
        if (item.token.isCancelled) {
          permit.complete();
        } else if (deadline != null &&
            (!now.isBefore(deadline) ||
                (availableAt != null && !availableAt.isBefore(deadline)))) {
          final GenerationJob rejected = item._deferredResult!;
          permit.completeError(
            AdapterException(
              rejected.sanitizedErrorCode ?? 'rate_limited',
              rejected.sanitizedMessage ?? '请求触发服务限流。',
              httpStatus: rejected.httpStatus,
              requestId: rejected.providerRequestId,
              failureStage: rejected.failureStage ?? 'submission',
            ),
          );
        } else if ((availableAt != null && availableAt.isAfter(now)) ||
            !throttle.canSubmit) {
          if (availableAt != null && availableAt.isAfter(now)) {
            wakeAtEarliest(availableAt);
          }
          if (deadline != null) wakeAtEarliest(deadline);
          continue;
        } else {
          attempt.submissionEpoch = throttle.epoch;
          attempt.submitted = true;
          throttle.submitted++;
          throttle.recordSubmission(now);
          item.status = JobStatus.waiting;
          changed = true;
          permit.complete();
        }
        attempt.submissionPermit = null;
      }

      for (final QueuedGeneration item in List<QueuedGeneration>.of(_pending)) {
        if (item._settling ||
            item.token.isCancelled ||
            !_pending.contains(item)) {
          continue;
        }
        final GenerationThrottle throttle = _throttleFor(item);
        final DateTime? availableAt = throttle.nextSubmissionAt;
        final DateTime? deadline = item._retryDeadline;
        if (deadline != null) {
          if (!now.isBefore(deadline) ||
              (availableAt != null && !availableAt.isBefore(deadline))) {
            unawaited(
              _settleDeferred(item, _failedRateLimit(item._deferredResult!)),
            );
            continue;
          }
          wakeAtEarliest(deadline);
        }
        if (_running.length >= maxConcurrent || !throttle.hasSlot) continue;
        if (availableAt != null && availableAt.isAfter(now)) {
          wakeAtEarliest(availableAt);
          continue;
        }
        _start(item, throttle);
        changed = true;
      }

      final DateTime? scheduled = wakeAt;
      if (scheduled != null && isBusy) {
        final Duration delay = scheduled.difference(_now());
        // 远期 Retry-After 用长间隔分段等待，避免宿主计时器整数溢出。
        const Duration maxTimerDelay = Duration(days: 1);
        _timer = Timer(delay > maxTimerDelay ? maxTimerDelay : delay, _pump);
      }
      if (changed) _notify();
      if (!isBusy && (_total != 0 || _done != 0)) {
        _total = 0;
        _done = 0;
        _notify();
      }
    } finally {
      _pumping = false;
    }
  }

  void _start(QueuedGeneration item, GenerationThrottle throttle) {
    _pending.remove(item);
    item._retryingWith = null;
    if (item._deferredResult != null) item._retryCount++;
    item.status = JobStatus.preprocessing;
    final _RunningAttempt attempt = _RunningAttempt(throttle);
    _running[item] = attempt;
    throttle.inFlight++;
    item._beforeSubmission = () {
      final Completer<void> permit = Completer<void>();
      attempt.submissionPermit = permit;
      // 始终在当前调度轮结束后处理许可，包括同步开始提交的适配器。
      scheduleMicrotask(_pump);
      return permit.future;
    };
    unawaited(_execute(item, attempt));
  }

  Future<void> _execute(QueuedGeneration item, _RunningAttempt attempt) async {
    GenerationJob result;
    try {
      result = await generationService.run(
        initialJob: item.job.copyWith(retryCount: item.retryCount),
        profile: item.profile,
        cancelToken: item.token,
        onStatus: (JobStatus status) {
          if (status == JobStatus.queued && !attempt.rateLimitPending) {
            attempt.rateLimitPending = true;
            attempt.throttle.pendingRateLimits++;
          }
          if (status.isTerminal ||
              status == JobStatus.queued ||
              item.token.isCancelled) {
            return;
          }
          item.status = status;
          _notify();
        },
      );
    } catch (_) {
      result = item.token.isCancelled
          ? _cancelled(item.job)
          : _unexpected(item.job);
    }

    final SubmissionRateLimit? rateLimit = result.submissionRateLimit;
    final GenerationThrottle throttle = attempt.throttle;
    if (rateLimit != null) {
      final DateTime now = _now();
      throttle.recordRateLimit(
        now,
        rateLimit.retryAfter,
        attempt.submissionEpoch,
      );
      item._retryDeadline ??= now.add(_retryBudget);
      final DateTime next = throttle.nextSubmissionAt ?? now;
      if (!item.token.isCancelled &&
          item.retryCount < _maxRetries &&
          next.isBefore(item._retryDeadline!)) {
        _release(item, attempt);
        item._retryingWith = throttle;
        item._deferredResult = result;
        item.status = JobStatus.queued;
        final int firstNew = _pending.indexWhere(
          (pending) => pending._deferredResult == null,
        );
        _pending.insert(firstNew < 0 ? _pending.length : firstNew, item);
        _notify();
        _pump();
        return;
      }
      result = await _saveDeferred(
        item,
        item.token.isCancelled ? _cancelled(result) : _failedRateLimit(result),
      );
    } else if (result.succeeded && !item.token.isCancelled) {
      throttle.recordSuccess(attempt.submissionEpoch);
    }
    _release(item, attempt);
    _complete(item, result);
  }

  void _release(QueuedGeneration item, _RunningAttempt attempt) {
    _running.remove(item);
    attempt.throttle.inFlight--;
    if (attempt.submitted) attempt.throttle.submitted--;
    if (attempt.rateLimitPending) attempt.throttle.pendingRateLimits--;
    item._beforeSubmission = null;
  }

  Future<void> _settleDeferred(
    QueuedGeneration item,
    GenerationJob result,
  ) async {
    item._settling = true;
    item._retryingWith = null;
    result = await _saveDeferred(item, result);
    _pending.remove(item);
    _complete(item, result);
  }

  Future<GenerationJob> _saveDeferred(
    QueuedGeneration item,
    GenerationJob result,
  ) async {
    try {
      await generationService.saveDeferredResult(
        result.copyWith(retryCount: item.retryCount),
      );
      if (result.status != JobStatus.cancelled && item.token.isCancelled) {
        result = _cancelled(result);
        await generationService.saveDeferredResult(
          result.copyWith(retryCount: item.retryCount),
        );
      }
      return result;
    } catch (_) {
      return item.token.isCancelled ? _cancelled(result) : _unexpected(result);
    }
  }

  void _complete(QueuedGeneration item, GenerationJob result) {
    _finish(item, result.copyWith(retryCount: item.retryCount));
    _done++;
    _notify();
    _pump();
  }

  void _finish(QueuedGeneration item, GenerationJob result) {
    item._deferredResult = null;
    item.result = result;
    item.status = result.status;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    for (final MapEntry<QueuedGeneration, _RunningAttempt> entry
        in _running.entries) {
      entry.key.token.cancel();
      entry.value.submissionPermit?.complete();
    }
    for (final QueuedGeneration item in _pending) {
      item.token.cancel();
    }
    super.dispose();
  }

  GenerationJob _failedRateLimit(GenerationJob job) {
    final DateTime now = _now();
    return job.copyWith(
      status: JobStatus.failed,
      updatedAt: now,
      requestFinishedAt: now,
    );
  }

  GenerationJob _unexpected(GenerationJob job) {
    final DateTime now = _now();
    return job
        .copyWith(clearError: true)
        .copyWith(
          status: JobStatus.failed,
          updatedAt: now,
          requestFinishedAt: now,
          failureStage: 'storage',
          sanitizedErrorCode: 'unexpected',
          sanitizedMessage: '生成任务异常结束，请重试。',
        );
  }

  GenerationJob _cancelled(GenerationJob job) {
    final DateTime now = _now();
    return job
        .copyWith(clearError: true)
        .copyWith(
          status: JobStatus.cancelled,
          updatedAt: now,
          requestFinishedAt: now,
          sanitizedErrorCode: 'cancelled',
          sanitizedMessage: '已取消本地等待。',
        );
  }
}
