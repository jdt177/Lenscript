import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lenscript/app/app.dart';
import 'package:lenscript/app/app_controller.dart';
import 'package:lenscript/app/app_services.dart';
import 'package:lenscript/app/draft_controller.dart';
import 'package:lenscript/app/router.dart';
import 'package:lenscript/app/theme/app_theme.dart';
import 'package:lenscript/core/media/gallery_saver.dart';
import 'package:lenscript/core/media/image_import_service.dart';
import 'package:lenscript/core/media/share_service.dart';
import 'package:lenscript/core/models/enums.dart';
import 'package:lenscript/core/models/generation_job.dart';
import 'package:lenscript/core/models/provider_profile.dart';
import 'package:lenscript/core/models/skill.dart';
import 'package:lenscript/core/providers/image_edit_adapter.dart';
import 'package:lenscript/core/providers/provider_registry.dart';
import 'package:lenscript/core/services/generation_queue.dart';
import 'package:lenscript/core/services/generation_service.dart';
import 'package:lenscript/core/storage/history_repository.dart';
import 'package:lenscript/core/storage/provider_repository.dart';
import 'package:lenscript/core/storage/secure_key_store.dart';
import 'package:lenscript/core/storage/settings_repository.dart';
import 'package:lenscript/core/storage/skill_repository.dart';
import 'package:lenscript/features/generation/generation_failure_details.dart';
import 'package:lenscript/features/generation/generation_page.dart';
import 'package:lenscript/features/generation/generation_request.dart';

const String _sensitive = 'sk-test-credential-1234567890';
const String _signedUrl = 'https://example.invalid/image?signature=private';
const String _base64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR4nGNgYAAAAAMAAWgmWQ0AAAAASUVORK5CYII=';

void main() {
  testWidgets('作品行与失败详情入口均可点击，复制时只包含安全诊断', (tester) async {
    tester.view.physicalSize = const Size(380, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final DateTime time = DateTime(2026, 12, 3, 15, 30);
    final GenerationJob latest = GenerationJob(
      jobId: 'latest',
      createdAt: time,
      updatedAt: time,
      status: JobStatus.failed,
      sourceLocalPath: 'unused.jpg',
      resolvedPrompt: '近期提交的图片',
      providerProfileId: _profile.id,
      adapterProtocol: _profile.protocolType.id,
      modelId: _profile.modelId,
      requestFinishedAt: time,
      sanitizedErrorCode: 'rate_limited',
      sanitizedMessage: '服务余额或配额不足（429），请检查账户用量与计费设置。',
      failureStage: 'submission',
      httpStatus: 429,
      retryCount: 2,
      providerRequestId: 'req_abc-123',
    );
    final GenerationJob legacy = GenerationJob.fromMap(<String, Object?>{
      'jobId': 'legacy',
      'createdAt': time.subtract(const Duration(hours: 1)).toIso8601String(),
      'updatedAt': time.toIso8601String(),
      'status': 'failed',
      'sourceLocalPath': 'unused.jpg',
      'resolvedPrompt': '旧版提交的图片',
      'adapterProtocol': 'dashscope_wanx',
      'modelId': _sensitive,
      'sanitizedErrorCode': 'task_failed',
      'sanitizedMessage':
          '任务失败：{ "payload": "$_base64", "key": "$_sensitive", "url": "$_signedUrl" }' *
          15,
    });
    final AppServices services = _services(<GenerationJob>[legacy]);
    // 覆盖刚结束且还在队列快照中的任务，旧分支会为它打开进度页。
    final _Queue queue = services.queue as _Queue;
    queue.retained.add(
      QueuedGeneration(job: latest, profile: _profile)
        ..status = JobStatus.failed
        ..result = latest,
    );
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map<Object?, Object?>)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    appRouter.go('/works');
    await tester.pumpWidget(LenscriptApp(services: services));
    await tester.pumpAndSettle();
    expect(find.text('查看失败详情'), findsNWidgets(2));
    await tester.tap(find.text('近期提交的图片'));
    await tester.pumpAndSettle();
    expect(find.text('失败详情'), findsOneWidget);
    expect(find.text('服务余额不足或配额已用完。'), findsOneWidget);
    expect(find.text('检查服务商账户余额、用量上限与计费设置。'), findsOneWidget);
    expect(find.text('示例引擎'), findsOneWidget);
    expect(find.text('sample/image-edit-2'), findsOneWidget);
    expect(find.text('2026-12-03 15:30:00'), findsNWidgets(2));
    expect(find.text('提交请求'), findsOneWidget);
    expect(find.text('HTTP 状态码'), findsOneWidget);
    expect(find.text('429'), findsOneWidget);
    expect(find.text('req_abc-123'), findsOneWidget);
    expect(find.text('自动重试次数'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    await tester.ensureVisible(find.text('复制诊断信息'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('复制诊断信息'));
    await tester.pumpAndSettle();
    expect(copied, contains('请求编号：req_abc-123'));
    expect(find.text('诊断信息已复制'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    final Finder legacyCard = find.byKey(const ValueKey<String>('work_legacy'));
    await tester.tap(
      find.descendant(of: legacyCard, matching: find.text('查看失败详情')),
    );
    await tester.pumpAndSettle();
    expect(find.text('服务返回了任务失败状态。'), findsOneWidget);
    expect(find.text('等待模型生成'), findsOneWidget);
    expect(find.text('阿里云百炼 · 通义万相'), findsOneWidget);
    expect(find.text('HTTP 状态码'), findsNothing);
    expect(find.text('自动重试次数'), findsNothing);
    expect(find.textContaining(_sensitive), findsNothing);
    expect(find.textContaining(_signedUrl), findsNothing);
    expect(find.textContaining(_base64), findsNothing);
    await tester.ensureVisible(find.text('复制诊断信息'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('复制诊断信息'));
    await tester.pumpAndSettle();
    expect(copied, contains('错误代码：task_failed'));
    expect(copied, isNot(contains(_sensitive)));
    expect(copied, isNot(contains(_signedUrl)));
    expect(copied, isNot(contains(_base64)));
    expect((services.generationService as _GenerationService).calls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('生成失败复用详情，只有点击重试才重新排队', (tester) async {
    final AppServices services = _services(<GenerationJob>[]);
    final DateTime time = DateTime(2026, 12, 3);
    final GenerationJob job = GenerationJob(
      jobId: 'view-failed',
      createdAt: time,
      updatedAt: time,
      status: JobStatus.draft,
      sourceLocalPath: 'assets/demo/demo_landscape.jpg',
      modelId: _profile.modelId,
    );
    final QueuedGeneration item = QueuedGeneration(job: job, profile: _profile)
      ..status = JobStatus.failed
      ..result = job.copyWith(
        status: JobStatus.failed,
        failureStage: 'download',
        httpStatus: 504,
        sanitizedErrorCode: 'timeout',
        providerRequestId: _sensitive,
      );
    await tester.pumpWidget(
      AppScope(
        services: services,
        child: MaterialApp(
          theme: AppTheme.build(),
          home: GenerationPage(
            request: GenerationRequest(
              job: job,
              profile: _profile,
              existingItem: item,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(GenerationFailureDetails), findsOneWidget);
    expect(find.text('下载结果图片超时。'), findsOneWidget);
    expect(find.text('504'), findsOneWidget);
    expect(find.text('请求编号'), findsNothing);
    expect(find.textContaining(_sensitive), findsNothing);
    final _GenerationService fake =
        services.generationService as _GenerationService;
    expect(fake.calls, 0);

    await tester.scrollUntilVisible(find.text('重试'), 250);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(fake.calls, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}

const ProviderProfile _profile = ProviderProfile(
  id: 'test-profile',
  displayName: '示例引擎',
  protocolType: ProtocolType.openaiImages,
  modelId: 'sample/image-edit-2',
  baseUrl: 'https://example.invalid/v1',
  credentialId: 'credential-not-used',
);

AppServices _services(List<GenerationJob> jobs) {
  final _History history = _History(jobs);
  final ProviderRegistry registry = ProviderRegistry(
    resolveCredential: (_) async => null,
  );
  final _GenerationService service = _GenerationService(
    history: history,
    registry: registry,
  );
  final SettingsRepository settings = SettingsRepository();
  final SecureKeyStore keyStore = SecureKeyStore();
  final ProviderRepository providers = ProviderRepository(keyStore: keyStore);
  final SkillRepository skills = _Skills(settings: settings);
  return AppServices(
    keyStore: keyStore,
    settingsRepo: settings,
    providerRepo: providers,
    skillRepo: skills,
    historyRepo: history,
    registry: registry,
    generationService: service,
    queue: _Queue(generationService: service),
    imageImport: ImageImportService(),
    gallerySaver: const GallerySaver(),
    shareService: const ShareService(),
    controller: AppController(
      settingsRepo: settings,
      providerRepo: providers,
      skillRepo: skills,
      initialProviders: <ProviderProfile>[_profile],
      initialized: true,
    ),
    draft: DraftController(),
  );
}

class _Queue extends GenerationQueueController {
  _Queue({required super.generationService});
  final List<QueuedGeneration> retained = <QueuedGeneration>[];

  @override
  List<QueuedGeneration> get activeItems => <QueuedGeneration>[
    ...retained,
    ...super.activeItems,
  ];
}

class _History extends HistoryRepository {
  _History(this.jobs);
  final List<GenerationJob> jobs;

  @override
  Future<List<GenerationJob>> all({int limit = 200}) async =>
      jobs.take(limit).toList();

  @override
  Future<GenerationJob?> getById(String jobId) async =>
      jobs.where((job) => job.jobId == jobId).firstOrNull;
}

class _Skills extends SkillRepository {
  _Skills({required super.settings});

  @override
  Future<List<Skill>> loadSkills() async => <Skill>[];
}

class _GenerationService extends GenerationService {
  _GenerationService({required super.history, required super.registry});
  int calls = 0;

  @override
  Future<GenerationJob> run({
    required GenerationJob initialJob,
    required ProviderProfile profile,
    required CancelToken cancelToken,
    StatusCallback? onStatus,
  }) async {
    calls++;
    return initialJob.copyWith(
      status: JobStatus.failed,
      sanitizedErrorCode: 'timeout',
    );
  }
}
