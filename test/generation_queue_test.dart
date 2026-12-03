import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart' as dio;
import 'package:flutter_test/flutter_test.dart';
import 'package:lenscript/core/models/enums.dart';
import 'package:lenscript/core/models/generation_job.dart';
import 'package:lenscript/core/models/provider_profile.dart';
import 'package:lenscript/core/providers/azure_openai_image_adapter.dart';
import 'package:lenscript/core/providers/image_edit_adapter.dart';
import 'package:lenscript/core/providers/provider_registry.dart';
import 'package:lenscript/core/services/generation_queue.dart';
import 'package:lenscript/core/services/generation_service.dart';
import 'package:lenscript/core/storage/history_repository.dart';
import 'package:lenscript/features/generation/generation_request.dart';

void main() {
  test('任务异常后继续，重复 job ID 只执行一次，空闲时重置计数', () async {
    final _FakeService service = _FakeService((job, token, onStatus) async {
      if (job.jobId == 'bad') throw StateError('internal detail');
      onStatus?.call(JobStatus.succeeded);
      return job.copyWith(status: JobStatus.succeeded);
    });
    final GenerationQueueController queue = GenerationQueueController(
      generationService: service,
    );
    addTearDown(queue.dispose);
    final QueuedGeneration bad = _item('bad');
    final QueuedGeneration good = _item('good');
    final QueuedGeneration duplicate = _item('good');
    queue.enqueueBatch(<QueuedGeneration>[bad, good, duplicate]);
    expect(queue.enqueue(_item('bad')), same(bad));
    expect(queue.total, 2);
    await _whenIdle(queue);

    expect(service.started, <String>['bad', 'good']);
    expect(bad.status, JobStatus.failed);
    expect(bad.result?.sanitizedErrorCode, 'unexpected');
    expect(bad.result?.sanitizedMessage, isNot(contains('internal detail')));
    expect(good.result?.status, JobStatus.succeeded);
    expect(queue.activeItems, isEmpty);
    expect(queue.done, 0);
    expect(queue.total, 0);
  });

  test('取消等待，与本地结束同步；只能在终态重试一次', () async {
    final Completer<void> finishFirst = Completer<void>();
    final Completer<void> finishSecond = Completer<void>();
    int runs = 0;
    final _FakeService service = _FakeService((job, token, onStatus) async {
      if (job.jobId == 'blocker') {
        await token.dioToken.whenCancel;
        await finishFirst.future;
        token.throwIfCancelled();
      }
      if (++runs == 1) {
        onStatus?.call(JobStatus.waiting);
        await token.dioToken.whenCancel;
        onStatus?.call(JobStatus.submitting);
        await finishFirst.future;
        token.throwIfCancelled();
      }
      await finishSecond.future;
      return job.copyWith(status: JobStatus.succeeded);
    });
    final GenerationQueueController queue = GenerationQueueController(
      generationService: service,
    );
    addTearDown(queue.dispose);
    final GenerationRequest request = GenerationRequest(
      job: _job('same'),
      profile: _profile,
    );
    final QueuedGeneration current = request.enqueue(queue);
    final QueuedGeneration pending = _item('pending');
    queue.enqueueBatch(<QueuedGeneration>[_item('blocker'), pending]);
    queue.cancelAll();
    await Future<void>.delayed(Duration.zero);

    expect(current.token.isCancelled, isTrue);
    expect(current.status, JobStatus.waiting);
    expect(queue.total, 2);
    expect(pending.status, JobStatus.cancelled);
    expect(pending.result?.status, JobStatus.cancelled);
    expect(request.enqueue(queue), same(current));
    expect(request.retry(queue), same(current));
    finishFirst.complete();
    await _whenIdle(queue);
    expect(current.status, JobStatus.cancelled);
    expect(request.enqueue(queue), same(current));

    final QueuedGeneration retry = request.retry(queue);
    expect(retry, isNot(same(current)));
    expect(retry.token.isCancelled, isFalse);
    expect(request.retry(queue), same(retry));
    finishSecond.complete();
    await _whenIdle(queue);
    expect(service.started, <String>['same', 'blocker', 'same']);
    expect(retry.result?.status, JobStatus.succeeded);
    expect(request.enqueue(queue), same(retry));
    expect(request.retry(queue), same(retry));
  });

  test('打开已完成的现有任务不会再次提交', () async {
    final service = _FakeService(
      (job, token, onStatus) async => job.copyWith(status: JobStatus.succeeded),
    );
    final queue = GenerationQueueController(generationService: service);
    addTearDown(queue.dispose);
    final item = queue.enqueue(_item('completed'));
    await _whenIdle(queue);
    final request = GenerationRequest(
      job: item.job,
      profile: item.profile,
      existingItem: item,
    );
    expect(request.enqueue(queue), same(item));
    expect(request.retry(queue), same(item));
    expect(queue.isBusy, isFalse);
    expect(service.started, ['completed']);
  });

  test('单次最多十张，三引擎总并发最多十张', () async {
    final complete = Completer<void>();
    final service = _FakeService((job, token, onStatus) async {
      await token.waitForSubmission();
      await complete.future;
      return job.copyWith(status: JobStatus.succeeded);
    });
    final queue = GenerationQueueController(generationService: service);
    addTearDown(queue.dispose);
    final magpie = List<QueuedGeneration>.generate(
      10,
      (i) => _item('magpie-$i', profile: _magpie),
    );
    expect(
      () => queue.enqueueBatch([...magpie, _item('extra')]),
      throwsArgumentError,
    );
    expect(queue.isBusy, isFalse);

    queue.enqueueBatch(magpie);
    expect(queue.running.length, 6);
    queue.enqueueBatch([_item('a1'), _item('a2'), _item('a3')]);
    final other = _profile.copyWith(baseUrl: 'https://other.example');
    queue.enqueueBatch([
      _item('b1', profile: other),
      _item('b2', profile: other),
    ]);
    expect(queue.running.length, GenerationQueueController.maxConcurrent);
    expect(queue.pending.length, 5);
    expect(queue.current, same(queue.running.first));
    expect(queue.activeItems.length, 15);
    int doneAtEnd = 0;
    queue.addListener(() {
      if (!queue.isBusy && queue.done > 0) doneAtEnd = queue.done;
    });
    complete.complete();
    await _whenIdle(queue);
    expect(doneAtEnd, 15);
    expect(service.started.toSet().length, 15);
  });

  test('同端点和模型的不同配置共享冷启动，并在会话内渐增', () async {
    final completions = <Completer<void>>[];
    final service = _FakeService((job, token, onStatus) async {
      final complete = Completer<void>();
      completions.add(complete);
      await complete.future;
      return job.copyWith(status: JobStatus.succeeded);
    });
    final queue = GenerationQueueController(generationService: service);
    addTearDown(queue.dispose);
    final sameEngine = ProviderProfile(
      id: 'test-copy',
      displayName: '复制的配置',
      protocolType: _profile.protocolType,
      baseUrl: '${_profile.baseUrl}/',
      modelId: _profile.modelId,
      credentialId: 'another-credential',
    );
    queue.enqueueBatch([_item('a1'), _item('a2', profile: sameEngine)]);
    expect(queue.running.length, 2);
    for (final complete in completions) {
      complete.complete();
    }
    await _whenIdle(queue);
    completions.clear();

    queue.enqueueBatch([
      _item('a3'),
      _item('a4', profile: sameEngine),
      _item('a5'),
    ]);
    expect(queue.running.length, 3);
    for (final complete in completions) {
      complete.complete();
    }
    await _whenIdle(queue);
  });

  testWidgets('Wanx 同时两张、每秒只发两次；Qwen 每分钟只发五次', (tester) async {
    final submitted = <String, int>{'wanx': 0, 'qwen': 0};
    final service = _FakeService((job, token, onStatus) async {
      await token.waitForSubmission();
      submitted.update(job.jobId.split('-').first, (n) => n + 1);
      return job.copyWith(status: JobStatus.succeeded);
    });
    final queue = GenerationQueueController(
      generationService: service,
      now: tester.binding.clock.now,
    );
    addTearDown(queue.dispose);
    queue.enqueueBatch([
      for (int i = 0; i < 4; i++) _item('wanx-$i', profile: _wanx),
      for (int i = 0; i < 6; i++) _item('qwen-$i', profile: _qwen),
    ]);
    expect(queue.running.where((item) => item.profile == _wanx).length, 2);
    await tester.pump();
    expect(submitted, {'wanx': 2, 'qwen': 5});
    await tester.pump(const Duration(milliseconds: 999));
    expect(submitted['wanx'], 2);
    await tester.pump(const Duration(milliseconds: 1));
    expect(submitted['wanx'], 4);
    await tester.pump(const Duration(seconds: 58, milliseconds: 999));
    expect(submitted['qwen'], 5);
    await tester.pump(const Duration(milliseconds: 1));
    expect(submitted['qwen'], 6);
    expect(queue.isBusy, isFalse);
  });

  testWidgets('Retry-After 拦截已预处理的同引擎请求，其他引擎继续', (tester) async {
    final preprocessor = Completer<void>();
    final finishPrepared = Completer<void>();
    final submitted = <String>[];
    final service = _FakeService((job, token, onStatus) async {
      if (job.jobId == 'prepared') await preprocessor.future;
      await token.waitForSubmission();
      submitted.add(job.jobId);
      if (job.jobId == 'limited' && job.retryCount == 0) {
        return _limited(job, seconds: 7);
      }
      if (job.jobId == 'prepared') await finishPrepared.future;
      return job.copyWith(status: JobStatus.succeeded);
    });
    final queue = GenerationQueueController(
      generationService: service,
      now: tester.binding.clock.now,
    );
    addTearDown(queue.dispose);
    final start = tester.binding.clock.now();
    final limited = _item('limited');
    final prepared = _item('prepared');
    final later = _item('later');
    final other = _item('other', profile: _magpie);
    queue.enqueueBatch([limited, prepared, later, other]);
    await tester.pump();
    expect(queue.enqueue(_item('limited')), same(limited));
    expect(limited.status, JobStatus.queued);
    expect(limited.retryAt, start.add(const Duration(seconds: 7)));
    expect(other.status, JobStatus.succeeded);
    preprocessor.complete();
    await tester.pump(const Duration(seconds: 6));
    expect(submitted, ['limited', 'other']);
    await tester.pump(const Duration(seconds: 1));
    expect(submitted, ['limited', 'other', 'prepared']);
    finishPrepared.complete();
    await tester.pump();
    expect(submitted, ['limited', 'other', 'prepared', 'limited', 'later']);
    expect(limited.result?.retryCount, 1);
    expect(queue.isBusy, isFalse);
  });

  testWidgets('一波 429 共用最长冷却，只降一次并发，取消等待许可的请求', (tester) async {
    final prepare = Completer<void>();
    final finish = Completer<void>();
    final submitted = <String>[];
    final service = _FakeService((job, token, onStatus) async {
      if (job.jobId.startsWith('prepare')) await prepare.future;
      await token.waitForSubmission();
      submitted.add(job.jobId);
      if (job.retryCount == 0 && job.jobId.startsWith('limited')) {
        return _limited(job, seconds: job.jobId == 'limited-a' ? 3 : 5);
      }
      await finish.future;
      return job.copyWith(status: JobStatus.succeeded);
    });
    final queue = GenerationQueueController(
      generationService: service,
      now: tester.binding.clock.now,
    );
    addTearDown(queue.dispose);
    final first = _item('limited-a', profile: _magpie);
    final second = _item('limited-b', profile: _magpie);
    final prepared = List.generate(
      4,
      (i) => _item('prepare-$i', profile: _magpie),
    );
    queue.enqueueBatch([first, second, ...prepared]);
    await tester.pump();
    expect(first.retryAt, second.retryAt);
    prepare.complete();
    await tester.pump(const Duration(seconds: 4));
    expect(submitted, ['limited-a', 'limited-b']);
    await tester.pump(const Duration(seconds: 1));
    expect(submitted, [
      'limited-a',
      'limited-b',
      'prepare-0',
      'prepare-1',
      'prepare-2',
    ]);
    queue.cancel(prepared.last);
    await tester.pump();
    expect(prepared.last.status, JobStatus.cancelled);
    finish.complete();
    await tester.pump();
    expect(submitted.where((id) => id == 'prepare-3'), isEmpty);
    expect(first.result?.retryCount, 1);
    expect(second.result?.retryCount, 1);
    expect(queue.isBusy, isFalse);
  });

  testWidgets('冷却取消会落盘，重试次数与预算均有上限', (tester) async {
    final service = _FakeService((job, token, onStatus) async {
      await token.waitForSubmission();
      return _limited(job, seconds: job.jobId == 'huge' ? 9000000000000 : null);
    });
    final queue = GenerationQueueController(
      generationService: service,
      now: tester.binding.clock.now,
    );
    addTearDown(queue.dispose);
    final cancelled = queue.enqueue(_item('cancelled'));
    await tester.pump();
    expect(cancelled.retryAt, isNotNull);
    queue.cancel(cancelled);
    await tester.pump();
    expect(cancelled.status, JobStatus.cancelled);
    expect(service.saved.single.status, JobStatus.cancelled);
    expect(service.saved.single.providerRequestId, isNull);
    expect(cancelled.result?.retryCount, 0);
    expect(queue.isBusy, isFalse);

    final exhausted = queue.enqueue(_item('exhausted'));
    await tester.pump(const Duration(seconds: 2));
    expect(service.started.where((id) => id == 'exhausted').length, 1);
    for (final seconds in [4, 8, 16]) {
      await tester.pump(Duration(seconds: seconds));
    }
    expect(service.started.where((id) => id == 'exhausted').length, 4);
    expect(exhausted.result?.sanitizedErrorCode, 'rate_limited');
    expect(exhausted.result?.retryCount, 3);
    expect(exhausted.result?.providerRequestId, 'request-123');
    expect(exhausted.result?.httpStatus, 429);
    expect(exhausted.result?.failureStage, 'submission');
    expect(exhausted.status, JobStatus.failed);
    expect(service.started.where((id) => id == 'cancelled').length, 1);

    final huge = queue.enqueue(_item('huge', profile: _magpie));
    await tester.pump();
    expect(huge.result?.status, JobStatus.failed);
    expect(huge.result?.retryCount, 0);
    expect(queue.isBusy, isFalse);
  });

  test('真实服务将安全限流写为排队，保留脱敏诊断并兼容旧快照', () async {
    final history = _History();
    final token = CancelToken();
    final adapter = _RejectingAdapter();
    final service = GenerationService(
      history: history,
      registry: _Registry(adapter),
    );
    final job = _job('limited').copyWith(retryCount: 2);
    final waiting = await service.run(
      initialJob: job,
      profile: _profile,
      cancelToken: token,
    );
    expect(waiting.submissionRateLimit?.retryAfter, const Duration(seconds: 4));
    expect(waiting.requestFinishedAt, isNull);
    expect(history.saved.last.status, JobStatus.queued);
    expect(history.saved.every((job) => !job.status.isTerminal), isTrue);
    expect(
      GenerationJob.fromMap(waiting.toMap()).providerRequestId,
      'request-123',
    );
    expect(GenerationJob.fromMap(waiting.toMap()).retryCount, 2);
    expect(
      GenerationJob.fromMap(waiting.toMap()..remove('retryCount')).retryCount,
      0,
    );
    expect(GenerationJob.fromMap(waiting.toMap()).submissionRateLimit, isNull);
    expect(waiting.copyWith(clearError: true).failureStage, isNull);
    expect(waiting.copyWith(clearError: true).providerRequestId, isNull);

    adapter.retryable = false;
    final failed = await service.run(
      initialJob: job,
      profile: _profile,
      cancelToken: token,
    );
    expect(failed.status, JobStatus.failed);
    expect(failed.submissionRateLimit, isNull);
    expect(failed.failureStage, 'download');
    expect(failed.httpStatus, 429);
    expect(failed.providerRequestId, isNull);
    expect(history.saved.last.status, JobStatus.failed);
  });

  for (final bool cancelDownload in <bool>[false, true]) {
    test('取消活跃 ${cancelDownload ? '下载' : '提交'}，结束 Dio 等待并沿用同一令牌', () async {
      final Directory temp = await Directory.systemTemp.createTemp(
        'lenscript-cancel-',
      );
      addTearDown(() => temp.delete(recursive: true));
      final File input = File('${temp.path}/input.png')
        ..writeAsBytesSync(<int>[1]);
      final _StalledTransport transport = _StalledTransport(cancelDownload);
      final dio.Dio client = dio.Dio()..httpClientAdapter = transport;
      addTearDown(() => client.close(force: true));
      final AzureOpenAiImageAdapter adapter = AzureOpenAiImageAdapter(
        resolveCredential: (_) async => 'fake-key',
        dio: client,
      );
      final CancelToken token = CancelToken();
      final Future<EditResult> editing = adapter.editImage(
        EditRequest(
          jobId: 'test',
          inputImagePath: input.path,
          resolvedPrompt: 'test',
          modelId: 'test',
        ),
        profile: _profile,
        cancelToken: token,
      );
      final Future<void> failure = expectLater(
        editing,
        throwsA(
          isA<AdapterException>().having((e) => e.code, 'code', 'cancelled'),
        ),
      );
      await transport.started.future.timeout(const Duration(seconds: 5));
      token.cancel();
      await transport.cancelled.future.timeout(const Duration(seconds: 5));
      await failure.timeout(const Duration(seconds: 5));
      expect(
        transport.methods,
        cancelDownload ? <String>['POST', 'GET'] : <String>['POST'],
      );
    });
  }
}

const ProviderProfile _profile = ProviderProfile(
  id: 'test',
  displayName: 'Test',
  protocolType: ProtocolType.azureOpenai,
  modelId: 'test',
  baseUrl: 'https://test.example',
);

const ProviderProfile _magpie = ProviderProfile(
  id: 'magpie',
  displayName: 'Magpie',
  protocolType: ProtocolType.openaiImages,
  modelId: 'codex/gpt-image-2',
  baseUrl: 'http://100.91.111.0:3425/v1',
);
const ProviderProfile _wanx = ProviderProfile(
  id: 'wanx',
  displayName: 'Wanx',
  protocolType: ProtocolType.dashscopeWanx,
  modelId: 'wanx2.1-imageedit',
);
const ProviderProfile _qwen = ProviderProfile(
  id: 'qwen',
  displayName: 'Qwen',
  protocolType: ProtocolType.dashscopeQwenEdit,
  modelId: 'qwen-image-3.0-pro',
);

GenerationJob _job(String id, {String model = 'test'}) => GenerationJob(
  modelId: model,
  jobId: id,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  status: JobStatus.draft,
  sourceLocalPath: '$id.png',
);

QueuedGeneration _item(String id, {ProviderProfile profile = _profile}) =>
    QueuedGeneration(
      job: _job(id, model: profile.modelId),
      profile: profile,
    );

GenerationJob _limited(GenerationJob job, {int? seconds}) => job.copyWith(
  status: JobStatus.queued,
  sanitizedErrorCode: 'rate_limited',
  sanitizedMessage: '服务限流。',
  failureStage: 'submission',
  httpStatus: 429,
  providerRequestId: 'request-123',
  submissionRateLimit: SubmissionRateLimit(
    retryAfter: seconds == null ? null : Duration(seconds: seconds),
  ),
);

Future<void> _whenIdle(GenerationQueueController queue) async {
  if (!queue.isBusy) return;
  final Completer<void> idle = Completer<void>();
  void onChanged() {
    if (!queue.isBusy && !idle.isCompleted) idle.complete();
  }

  queue.addListener(onChanged);
  try {
    await idle.future.timeout(const Duration(seconds: 5));
  } finally {
    queue.removeListener(onChanged);
  }
}

class _FakeService implements GenerationService {
  _FakeService(this.execute);

  final Future<GenerationJob> Function(
    GenerationJob,
    CancelToken,
    StatusCallback?,
  )
  execute;
  final List<String> started = <String>[];
  final List<GenerationJob> saved = [];

  @override
  Future<void> saveDeferredResult(GenerationJob job) async => saved.add(job);

  @override
  Future<GenerationJob> run({
    required GenerationJob initialJob,
    required ProviderProfile profile,
    required CancelToken cancelToken,
    StatusCallback? onStatus,
  }) {
    started.add(initialJob.jobId);
    return execute(initialJob, cancelToken, onStatus);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _History extends HistoryRepository {
  final List<GenerationJob> saved = [];

  @override
  Future<void> upsert(GenerationJob job) async => saved.add(job);
}

class _Registry extends ProviderRegistry {
  _Registry(this.adapter) : super(resolveCredential: (_) async => null);
  final ImageEditAdapter adapter;

  @override
  ImageEditAdapter adapterFor(ProtocolType type) => adapter;
}

class _RejectingAdapter implements ImageEditAdapter {
  bool retryable = true;

  @override
  Future<EditResult> editImage(
    EditRequest request, {
    required ProviderProfile profile,
    required CancelToken cancelToken,
  }) async {
    throw AdapterException(
      'rate_limited',
      '服务限流。',
      httpStatus: 429,
      requestId: retryable ? 'request-123' : 'sk-fake-key',
      retryableSubmission: retryable,
      retryAfter: const Duration(seconds: 4),
      failureStage: retryable ? 'submission' : 'download',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StalledTransport implements dio.HttpClientAdapter {
  _StalledTransport(this.cancelDownload);

  final bool cancelDownload;
  final List<String> methods = <String>[];
  final Completer<void> started = Completer<void>();
  final Completer<void> cancelled = Completer<void>();

  @override
  Future<dio.ResponseBody> fetch(
    dio.RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    methods.add(options.method);
    if (cancelDownload && options.method == 'POST') {
      return dio.ResponseBody.fromString(
        '{"data":[{"url":"https://cdn.test.example/image.png"}]}',
        200,
        headers: <String, List<String>>{
          dio.Headers.contentTypeHeader: <String>[dio.Headers.jsonContentType],
        },
      );
    }
    started.complete();
    await cancelFuture!;
    cancelled.complete();
    throw dio.DioException.requestCancelled(
      requestOptions: options,
      reason: 'test',
    );
  }

  @override
  void close({bool force = false}) {}
}
