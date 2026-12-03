import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:lenscript/app/app_controller.dart';
import 'package:lenscript/app/app_services.dart';
import 'package:lenscript/app/draft_controller.dart';
import 'package:lenscript/app/theme/app_theme.dart';
import 'package:lenscript/core/media/gallery_saver.dart';
import 'package:lenscript/core/media/image_import_service.dart';
import 'package:lenscript/core/media/share_service.dart';
import 'package:lenscript/core/models/enums.dart';
import 'package:lenscript/core/models/adjust_params.dart';
import 'package:lenscript/core/models/generation_job.dart';
import 'package:lenscript/core/models/provider_profile.dart';
import 'package:lenscript/core/models/skill.dart';
import 'package:lenscript/core/providers/provider_registry.dart';
import 'package:lenscript/core/services/generation_service.dart';
import 'package:lenscript/core/services/generation_queue.dart';
import 'package:lenscript/core/storage/history_repository.dart';
import 'package:lenscript/core/storage/provider_repository.dart';
import 'package:lenscript/core/storage/secure_key_store.dart';
import 'package:lenscript/core/storage/settings_repository.dart';
import 'package:lenscript/core/storage/skill_repository.dart';

import 'package:lenscript/features/home/home_page.dart';
import 'package:lenscript/features/picker/picker_page.dart';
import 'package:lenscript/features/editor/editor_page.dart';
import 'package:lenscript/features/adjust/adjust_page.dart';
import 'package:lenscript/features/skills/skills_page.dart';
import 'package:lenscript/features/skills/skill_detail_page.dart';
import 'package:lenscript/features/results/result_page.dart';
import 'package:lenscript/features/works/works_page.dart';
import 'package:lenscript/features/me/me_page.dart';
import 'package:lenscript/features/settings/settings_page.dart';
import 'package:lenscript/features/settings/providers_page.dart';
import 'package:lenscript/features/settings/preferences_page.dart';
import 'package:lenscript/features/settings/about_page.dart';
import 'package:lenscript/features/shell/app_shell.dart';

const String _fontFamily = 'NotoSansSC';

class FakeHistoryRepository extends HistoryRepository {
  FakeHistoryRepository(this._jobs);
  final List<GenerationJob> _jobs;
  @override
  Future<List<GenerationJob>> all({int limit = 200}) async => _jobs.take(limit).toList();
  @override
  Future<GenerationJob?> getById(String jobId) async {
    for (final GenerationJob j in _jobs) {
      if (j.jobId == jobId) return j;
    }
    return null;
  }
  @override
  Future<int> count() async => _jobs.length;
  @override
  Future<void> upsert(GenerationJob job) async {}
  @override
  Future<void> delete(String jobId) async {}
}

class FakeSkillRepository extends SkillRepository {
  FakeSkillRepository(this._skills) : super(settings: SettingsRepository());
  final List<Skill> _skills;
  @override
  Future<List<Skill>> loadSkills() async => _skills;
  @override
  Future<Skill?> byId(String id) async {
    for (final Skill s in _skills) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  Future<Set<String>> loadFavorites() async => <String>{};
  @override
  Future<void> toggleFavorite(String id, bool value) async {}
}

Future<List<Skill>> _loadSkillsFromAssets() async {
  const List<String> assets = SkillRepository.bundledAssets;
  final List<Skill> result = <Skill>[];
  for (final String a in assets) {
    final String raw = await File(a).readAsString();
    result.add(Skill.fromJson(jsonDecode(raw) as Map<String, Object?>));
  }
  return result;
}

AppServices _buildServices({
  required List<Skill> skills,
  required List<GenerationJob> jobs,
  ProviderProfile? provider,
  ImportedImage? draftImage,
  Skill? draftSkill,
}) {
  final FakeSkillRepository skillRepo = FakeSkillRepository(skills);
  final FakeHistoryRepository historyRepo = FakeHistoryRepository(jobs);
  final ProviderRepository providerRepo =
      ProviderRepository(keyStore: SecureKeyStore());
  final AppController controller = AppController(
    settingsRepo: SettingsRepository(),
    providerRepo: providerRepo,
    skillRepo: skillRepo,
    initialProviders: provider == null ? <ProviderProfile>[] : <ProviderProfile>[provider],
    initialFavorites: <String>{},
    initialized: true,
  );
  final ProviderRegistry registry =
      ProviderRegistry(resolveCredential: (String? id) async => null);
  final DraftController draft = DraftController();
  if (draftImage != null) {
    draft.setImage(draftImage);
    if (draftSkill != null) draft.applySkill(draftSkill);
  }
  return AppServices(
    keyStore: SecureKeyStore(),
    settingsRepo: SettingsRepository(),
    providerRepo: providerRepo,
    skillRepo: skillRepo,
    historyRepo: historyRepo,
    registry: registry,
    generationService: GenerationService(history: historyRepo, registry: registry),
    queue: GenerationQueueController(
        generationService: GenerationService(history: historyRepo, registry: registry)),
    imageImport: ImageImportService(),
    gallerySaver: const GallerySaver(),
    shareService: const ShareService(),
    controller: controller,
    draft: draft,
  );
}

void main() {
  late List<Skill> skills;

  setUpAll(() async {
    final File font = File('assets/fonts/NotoSansSC-Regular.ttf');
    if (font.existsSync()) {
      final Uint8List bytes = font.readAsBytesSync();
      final FontLoader loader = FontLoader(_fontFamily)
        ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }
    final File iconFont =
        File('D:/dev/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    if (iconFont.existsSync()) {
      final Uint8List ib = iconFont.readAsBytesSync();
      final FontLoader iconLoader = FontLoader('MaterialIcons')
        ..addFont(Future<ByteData>.value(ByteData.view(ib.buffer)));
      await iconLoader.load();
    }
    skills = await _loadSkillsFromAssets();
  });

  Widget withBottomNav(Widget page, int index) =>
      Scaffold(body: page, bottomNavigationBar: LsBottomNav(currentIndex: index, onTap: (_) {}));

  Future<void> pumpScreen(
    WidgetTester tester,
    AppServices services,
    Widget page,
    Key key,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.runAsync(() async {
      await tester.pumpWidget(
        AppScope(
          services: services,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(fontFamily: _fontFamily),
            home: RepaintBoundary(key: key, child: page),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
    });
  }

  final ProviderProfile provider = ProviderProfile(
    id: 'p1',
    displayName: '我的修图服务',
    protocolType: ProtocolType.openaiImages,
    modelId: 'gpt-image-1',
    baseUrl: 'https://api.openai.com/v1',
    credentialId: 'cred_p1',
    isDefault: true,
  );

  GenerationJob demoJob({String id = 'demo1', String skillId = 'lenscript.repair.quality_enhance.v1'}) {
    final DateTime now = DateTime.now();
    return GenerationJob(
      jobId: id,
      createdAt: now.subtract(const Duration(hours: 2)),
      updatedAt: now,
      status: JobStatus.succeeded,
      sourceLocalPath: 'assets/demo/demo_portrait.jpg',
      resultLocalPath: 'assets/demo/demo_warm.jpg',
      selectedSkillId: skillId,
      resolvedPrompt: '请对输入照片进行画质增强：提升整体清晰度与细节层次，适度增强局部对比，抑制噪点，保持构图不变。',
      providerProfileId: 'p1',
      adapterProtocol: 'openai_images',
      modelId: 'gpt-image-1',
    );
  }

  testWidgets('home', (WidgetTester tester) async {
    final Key key = UniqueKey();
    final AppServices s = _buildServices(skills: skills, jobs: <GenerationJob>[], provider: provider);
    await pumpScreen(tester, s, withBottomNav(const HomePage(), 0), key);
    await expectLater(find.byKey(key), matchesGoldenFile('shots/01_home.png'));
  });

  testWidgets('picker', (WidgetTester tester) async {
    final Key key = UniqueKey();
    final AppServices s = _buildServices(skills: skills, jobs: <GenerationJob>[], provider: provider);
    await pumpScreen(tester, s, const PickerPage(), key);
    await expectLater(find.byKey(key), matchesGoldenFile('shots/02_picker.png'));
  });

  testWidgets('editor', (WidgetTester tester) async {
    final Key key = UniqueKey();
    final ImportedImage img = const ImportedImage(
      path: 'assets/demo/demo_portrait.jpg',
      width: 933,
      height: 1400,
      bytes: 210000,
      format: 'JPG',
    );
    final AppServices s = _buildServices(
      skills: skills,
      jobs: <GenerationJob>[],
      provider: provider,
      draftImage: img,
      draftSkill: skills.first,
    );
    await pumpScreen(tester, s, const EditorPage(), key);
    await expectLater(find.byKey(key), matchesGoldenFile('shots/03_editor.png'));
  });

  testWidgets('adjust', (WidgetTester tester) async {
    final Key key = UniqueKey();
    const ImportedImage img = ImportedImage(
      path: 'assets/demo/demo_portrait.jpg',
      width: 933,
      height: 1400,
      bytes: 210000,
      format: 'JPG',
    );
    final AppServices s = _buildServices(
      skills: skills,
      jobs: <GenerationJob>[],
      provider: provider,
      draftImage: img,
    );
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.runAsync(() async {
      await tester.pumpWidget(
        AppScope(
          services: s,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(fontFamily: _fontFamily),
            home: RepaintBoundary(
              key: key,
              child: const AdjustPage(
                initialParams: AdjustParams(smooth: 45, whiten: 35, blush: 15),
              ),
            ),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(seconds: 3));
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }
      await tester.pumpAndSettle();
    });
    await tester.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('shots/13_adjust.png'));
  });

  testWidgets('skills', (WidgetTester tester) async {
    final Key key = UniqueKey();
    final AppServices s = _buildServices(skills: skills, jobs: <GenerationJob>[], provider: provider);
    await pumpScreen(tester, s, withBottomNav(const SkillsPage(), 1), key);
    await expectLater(find.byKey(key), matchesGoldenFile('shots/04_skills.png'));
  });

  testWidgets('skills_scrolled', (WidgetTester tester) async {
    final Key key = UniqueKey();
    final AppServices s = _buildServices(skills: skills, jobs: <GenerationJob>[], provider: provider);
    await pumpScreen(tester, s, withBottomNav(const SkillsPage(), 1), key);
    await tester.drag(find.byType(SkillsPage), const Offset(0, -2100));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump(const Duration(milliseconds: 100));
    await expectLater(find.byKey(key), matchesGoldenFile('shots/14_skills_landscape.png'));
  });

  testWidgets('skill_detail', (WidgetTester tester) async {
    final Key key = UniqueKey();
    final AppServices s = _buildServices(skills: skills, jobs: <GenerationJob>[], provider: provider);
    await pumpScreen(tester, s, SkillDetailPage(skillId: skills.first.id), key);
    await expectLater(find.byKey(key), matchesGoldenFile('shots/05_skill_detail.png'));
  });

  testWidgets('result', (WidgetTester tester) async {
    final Key key = UniqueKey();
    final AppServices s =
        _buildServices(skills: skills, jobs: <GenerationJob>[demoJob()], provider: provider);
    await pumpScreen(tester, s, const ResultPage(jobId: 'demo1'), key);
    await expectLater(find.byKey(key), matchesGoldenFile('shots/06_result.png'));
  });

  testWidgets('works', (WidgetTester tester) async {
    final Key key = UniqueKey();
    final AppServices s = _buildServices(
        skills: skills,
        jobs: <GenerationJob>[demoJob(), demoJob(id: 'demo2', skillId: skills[1].id)],
        provider: provider);
    await pumpScreen(tester, s, withBottomNav(const WorksPage(), 2), key);
    await expectLater(find.byKey(key), matchesGoldenFile('shots/07_works.png'));
  });

  testWidgets('me', (WidgetTester tester) async {
    final Key key = UniqueKey();
    final AppServices s = _buildServices(skills: skills, jobs: <GenerationJob>[demoJob()], provider: provider);
    await pumpScreen(tester, s, withBottomNav(const MePage(), 3), key);
    await expectLater(find.byKey(key), matchesGoldenFile('shots/08_me.png'));
  });

  testWidgets('settings', (WidgetTester tester) async {
    final Key key = UniqueKey();
    final AppServices s = _buildServices(skills: skills, jobs: <GenerationJob>[], provider: provider);
    await pumpScreen(tester, s, const SettingsPage(), key);
    await expectLater(find.byKey(key), matchesGoldenFile('shots/09_settings.png'));
  });

  testWidgets('providers', (WidgetTester tester) async {
    final Key key = UniqueKey();
    final AppServices s = _buildServices(skills: skills, jobs: <GenerationJob>[], provider: provider);
    await pumpScreen(tester, s, const ProvidersPage(), key);
    await expectLater(find.byKey(key), matchesGoldenFile('shots/10_providers.png'));
  });

  testWidgets('preferences', (WidgetTester tester) async {
    final Key key = UniqueKey();
    final AppServices s = _buildServices(skills: skills, jobs: <GenerationJob>[], provider: provider);
    await pumpScreen(tester, s, const PreferencesPage(), key);
    await expectLater(find.byKey(key), matchesGoldenFile('shots/11_preferences.png'));
  });

  testWidgets('about', (WidgetTester tester) async {
    final Key key = UniqueKey();
    final AppServices s = _buildServices(skills: skills, jobs: <GenerationJob>[], provider: provider);
    await pumpScreen(tester, s, const AboutPage(), key);
    await expectLater(find.byKey(key), matchesGoldenFile('shots/12_about.png'));
  });
}
