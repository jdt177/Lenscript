import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:lenscript/app/app_controller.dart';
import 'package:lenscript/app/app_services.dart';
import 'package:lenscript/app/draft_controller.dart';
import 'package:lenscript/app/theme/app_theme.dart';
import 'package:lenscript/core/media/gallery_saver.dart';
import 'package:lenscript/core/media/image_import_service.dart';
import 'package:lenscript/core/media/share_service.dart';
import 'package:lenscript/core/models/enums.dart';
import 'package:lenscript/core/models/generation_job.dart';
import 'package:lenscript/core/models/provider_profile.dart';
import 'package:lenscript/core/providers/image_edit_adapter.dart';
import 'package:lenscript/core/providers/provider_registry.dart';
import 'package:lenscript/core/services/generation_queue.dart';
import 'package:lenscript/core/services/generation_service.dart';
import 'package:lenscript/core/storage/history_repository.dart';
import 'package:lenscript/core/storage/provider_repository.dart';
import 'package:lenscript/core/storage/secure_key_store.dart';
import 'package:lenscript/core/storage/settings_repository.dart';
import 'package:lenscript/core/storage/skill_repository.dart';
import 'package:lenscript/features/generation/generation_page.dart';
import 'package:lenscript/features/generation/generation_request.dart';

class _FakeHistory extends HistoryRepository {
  _FakeHistory(this.jobs);
  final List<GenerationJob> jobs;
  @override
  Future<List<GenerationJob>> all({int limit = 200}) async => jobs.take(limit).toList();
  @override
  Future<GenerationJob?> getById(String jobId) async {
    for (final GenerationJob j in jobs) {
      if (j.jobId == jobId) return j;
    }
    return null;
  }

  @override
  Future<int> count() async => jobs.length;
  @override
  Future<void> upsert(GenerationJob job) async {}
  @override
  Future<void> delete(String jobId) async {}
}

class _FakeGenerationService extends GenerationService {
  _FakeGenerationService({required super.history, required super.registry});

  @override
  Future<GenerationJob> run({
    required GenerationJob initialJob,
    required ProviderProfile profile,
    required CancelToken cancelToken,
    StatusCallback? onStatus,
  }) async {
    onStatus?.call(JobStatus.preprocessing);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    final GenerationJob done = initialJob.copyWith(
      status: JobStatus.succeeded,
      updatedAt: DateTime.now(),
      resultLocalPath: 'assets/demo/demo_warm.jpg',
      requestFinishedAt: DateTime.now(),
    );
    onStatus?.call(JobStatus.succeeded);
    return done;
  }
}

void main() {
  testWidgets('生成成功后自动进入结果页', (WidgetTester tester) async {
    final ProviderProfile profile = ProviderProfile(
      id: 'p1',
      displayName: '很长很长的模型名用于测试布局',
      protocolType: ProtocolType.openaiImages,
      modelId: 'codex/gpt-image-2',
      baseUrl: 'https://api.example.com/v1',
      credentialId: 'cred_p1',
      isDefault: true,
    );
    final DateTime now = DateTime.now();
    final GenerationJob job = GenerationJob(
      jobId: 'job-nav-test',
      createdAt: now,
      updatedAt: now,
      status: JobStatus.draft,
      sourceLocalPath: 'assets/demo/demo_landscape.jpg',
      resolvedPrompt: '把这张照片调成暖色夕阳氛围，并保持人物和构图不变',
      providerProfileId: profile.id,
      adapterProtocol: profile.protocolType.id,
      modelId: profile.modelId,
    );
    final _FakeHistory history = _FakeHistory(<GenerationJob>[]);
    final ProviderRegistry registry = ProviderRegistry(resolveCredential: (String? id) async => null);
    final _FakeGenerationService service =
        _FakeGenerationService(history: history, registry: registry);
    final GenerationQueueController queue =
        GenerationQueueController(generationService: service);
    final SkillRepository skillRepo = SkillRepository(settings: SettingsRepository());
    final AppController controller = AppController(
      settingsRepo: SettingsRepository(),
      providerRepo: ProviderRepository(keyStore: SecureKeyStore()),
      skillRepo: skillRepo,
      initialProviders: <ProviderProfile>[profile],
      initialized: true,
    );
    final AppServices services = AppServices(
      keyStore: SecureKeyStore(),
      settingsRepo: SettingsRepository(),
      providerRepo: ProviderRepository(keyStore: SecureKeyStore()),
      skillRepo: skillRepo,
      historyRepo: history,
      registry: registry,
      generationService: service,
      queue: queue,
      imageImport: ImageImportService(),
      gallerySaver: const GallerySaver(),
      shareService: const ShareService(),
      controller: controller,
      draft: DraftController(),
    );

    final GenerationRequest request = GenerationRequest(job: job, profile: profile);
    final GoRouter router = GoRouter(
      initialLocation: '/generation',
      routes: <RouteBase>[
        GoRoute(
          path: '/generation',
          builder: (BuildContext context, GoRouterState state) =>
              GenerationPage(request: request),
        ),
        GoRoute(
          path: '/result/:jobId',
          builder: (BuildContext context, GoRouterState state) =>
              const Scaffold(body: Text('RESULT_PAGE')),
        ),
      ],
    );

    await tester.pumpWidget(
      AppScope(
        services: services,
        child: MaterialApp.router(theme: AppTheme.build(), routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('RESULT_PAGE'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
