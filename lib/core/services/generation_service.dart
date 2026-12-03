import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

import '../models/enums.dart';
import '../models/generation_job.dart';
import '../models/provider_profile.dart';
import '../media/image_preprocessor.dart';
import 'prompt_guard.dart';
import '../providers/image_edit_adapter.dart';
import '../providers/provider_registry.dart';
import '../storage/history_repository.dart';

typedef StatusCallback = void Function(JobStatus status);

/// 生成任务编排：状态机推进 + 结果落盘 + 历史快照。
class GenerationService {
  GenerationService({
    required HistoryRepository history,
    required ProviderRegistry registry,
    ImagePreprocessor? preprocessor,
  }) : _history = history,
       _registry = registry,
       _preprocessor = preprocessor ?? const ImagePreprocessor();

  final HistoryRepository _history;
  final ProviderRegistry _registry;
  final ImagePreprocessor _preprocessor;

  static String newJobId() {
    final int micros = DateTime.now().microsecondsSinceEpoch;
    final int rand = Random().nextInt(9999);
    return 'job_${micros}_$rand';
  }

  Future<Directory> _outputDir() async {
    final Directory base = await getApplicationDocumentsDirectory();
    final Directory dir = Directory('${base.path}/outputs');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// 落盘已进入历史的任务在等待重试期间的最终状态。
  Future<void> saveDeferredResult(GenerationJob job) => _history.upsert(job);

  /// 执行一次生成，持续落库并回调已知阶段。提交被明确限流时返回队列状态。
  Future<GenerationJob> run({
    required GenerationJob initialJob,
    required ProviderProfile profile,
    required CancelToken cancelToken,
    StatusCallback? onStatus,
  }) async {
    GenerationJob job = initialJob.copyWith(
      status: JobStatus.preprocessing,
      updatedAt: DateTime.now(),
      clearError: true,
      clearRequestFinishedAt: true,
    );
    String? uploadPath;
    final List<String> temporaryPaths = <String>[];
    String failureStage = 'storage';
    try {
      cancelToken.throwIfCancelled();
      await _history.upsert(job);
      onStatus?.call(job.status);
      failureStage = 'preprocessing';
      final ImageEditAdapter adapter = _registry.adapterFor(
        profile.protocolType,
      );
      final List<String> inputPaths = job.inputImagePaths;
      final List<String> preparedPaths = <String>[];
      for (final String input in inputPaths) {
        final String prepared = await _preprocessor.prepareForUpload(input);
        preparedPaths.add(prepared);
        if (prepared != input) temporaryPaths.add(prepared);
      }
      if (preparedPaths.length > 1) {
        // 现有适配器都以单图协议为基础：多图技能先合成参考图，
        // 让模型在一个画面里看到全部照片，再按提示词重新组织版式。
        uploadPath = await _preprocessor.composeContactSheet(preparedPaths);
        temporaryPaths.add(uploadPath);
      } else {
        uploadPath = preparedPaths.first;
      }
      cancelToken.throwIfCancelled();

      failureStage = 'storage';
      job = job.copyWith(
        status: JobStatus.submitting,
        updatedAt: DateTime.now(),
        requestStartedAt: DateTime.now(),
      );
      await _history.upsert(job);
      onStatus?.call(job.status);

      // 队列在提交许可放行时更新 UI；独立调用与本地 Mock 沿用原阶段回调。
      if (cancelToken.beforeSubmission == null ||
          profile.protocolType == ProtocolType.mock) {
        job = job.copyWith(
          status: JobStatus.waiting,
          updatedAt: DateTime.now(),
        );
        await _history.upsert(job);
        onStatus?.call(job.status);
      }

      cancelToken.throwIfCancelled();
      failureStage = 'submission';
      final String promptForModel = job.inputImagePaths.length > 1
          ? '本次输入包含 ${job.inputImagePaths.length} 张照片，已按从左到右、从上到下编号为 1–N；请严格按技能要求使用每一张照片，保持人物身份、主体和空间关系一致。\\n\\n${job.resolvedPrompt}'
          : job.resolvedPrompt;
      final EditResult result = await adapter.editImage(
        EditRequest(
          jobId: job.jobId,
          inputImagePath: uploadPath,
          resolvedPrompt: PromptGuard.harden(
            promptForModel,
            canvasAspectRatio:
                job.supportedOptionsSnapshot[PromptGuard.canvasOption]
                    as String?,
          ),
          modelId: job.modelId,
          negativePrompt: job.negativePrompt,
          supportedOptions: job.supportedOptionsSnapshot,
        ),
        profile: profile,
        cancelToken: cancelToken,
      );

      cancelToken.throwIfCancelled();
      failureStage = 'storage';
      final Directory out = await _outputDir();
      cancelToken.throwIfCancelled();
      final File outFile = File('${out.path}/${job.jobId}.png');
      await outFile.writeAsBytes(result.bytes, flush: true);

      job = job.copyWith(
        status: JobStatus.succeeded,
        updatedAt: DateTime.now(),
        resultLocalPath: outFile.path,
        requestFinishedAt: DateTime.now(),
        clearError: true,
      );
      await _history.upsert(job);
      onStatus?.call(job.status);
      return job;
    } on AdapterException catch (e) {
      final bool cancelled = cancelToken.isCancelled || e.code == 'cancelled';
      final bool rateLimited =
          !cancelled &&
          failureStage == 'submission' &&
          e.code == 'rate_limited' &&
          e.httpStatus == 429 &&
          e.retryableSubmission;
      final JobStatus status = cancelled
          ? JobStatus.cancelled
          : (rateLimited ? JobStatus.queued : JobStatus.failed);
      job = job.copyWith(
        status: status,
        updatedAt: DateTime.now(),
        requestFinishedAt: status.isTerminal ? DateTime.now() : null,
        sanitizedErrorCode: cancelled ? 'cancelled' : e.code,
        sanitizedMessage: cancelled ? '已取消本地等待。' : e.message,
        failureStage: cancelled ? null : e.failureStage ?? failureStage,
        httpStatus: cancelled ? null : e.httpStatus,
        providerRequestId: cancelled ? null : _safeRequestId(e.requestId),
        submissionRateLimit: rateLimited
            ? SubmissionRateLimit(retryAfter: e.retryAfter)
            : null,
      );
      // 尽早通知队列暂缓同引擎的提交，然后记录本次状态。
      if (rateLimited) onStatus?.call(status);
      await _history.upsert(job);
      if (!rateLimited) onStatus?.call(status);
      return job;
    } catch (_) {
      final bool cancelled = cancelToken.isCancelled;
      job = job.copyWith(
        status: cancelled ? JobStatus.cancelled : JobStatus.failed,
        updatedAt: DateTime.now(),
        requestFinishedAt: DateTime.now(),
        failureStage: cancelled ? null : failureStage,
        sanitizedErrorCode: cancelled ? 'cancelled' : 'unexpected',
        sanitizedMessage: cancelled ? '请求已取消。' : '处理失败，请检查照片与设备存储后重试。',
      );
      await _history.upsert(job);
      onStatus?.call(job.status);
      return job;
    } finally {
      for (final String temporary in temporaryPaths) {
        if (temporary == job.sourceLocalPath) continue;
        try {
          await File(temporary).delete();
        } on FileSystemException {
          // 系统缓存会自行回收，删除失败不改变生成结果。
        }
      }
    }
  }

  static final RegExp _requestIdFormat = RegExp(r'^[A-Za-z0-9_.:-]{1,128}$');
  static final RegExp _secretPrefix = RegExp(
    r'^(?:sk[-_]|gsk_|xai-|token[-_:]|bearer[-_:]|api[-_]?key[-_:]|AIza|eyJ)',
    caseSensitive: false,
  );

  static String? _safeRequestId(String? value) {
    if (value == null ||
        !_requestIdFormat.hasMatch(value) ||
        _secretPrefix.hasMatch(value)) {
      return null;
    }
    return value;
  }
}
