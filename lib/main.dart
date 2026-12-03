import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app/app.dart';
import 'app/app_controller.dart';
import 'app/app_services.dart';
import 'app/draft_controller.dart';
import 'app/theme/app_colors.dart';
import 'core/media/gallery_saver.dart';
import 'core/media/image_import_service.dart';
import 'core/media/share_service.dart';
import 'core/providers/provider_registry.dart';
import 'core/services/generation_service.dart';
import 'core/services/generation_queue.dart';
import 'core/services/queue_notification.dart';
import 'core/storage/history_repository.dart';
import 'core/storage/provider_repository.dart';
import 'core/storage/secure_key_store.dart';
import 'core/storage/settings_repository.dart';
import 'core/storage/skill_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.background,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final SecureKeyStore keyStore = SecureKeyStore();
  final SettingsRepository settingsRepo = SettingsRepository();
  final ProviderRepository providerRepo = ProviderRepository(keyStore: keyStore);
  final SkillRepository skillRepo = SkillRepository(settings: settingsRepo);
  final HistoryRepository historyRepo = HistoryRepository();
  final ProviderRegistry registry =
      ProviderRegistry(resolveCredential: keyStore.readKey);
  final GenerationService generationService =
      GenerationService(history: historyRepo, registry: registry);
  final GenerationQueueController queue =
      GenerationQueueController(generationService: generationService);
  QueueNotification.bind(queue);

  final AppController controller = AppController(
    settingsRepo: settingsRepo,
    providerRepo: providerRepo,
    skillRepo: skillRepo,
  );
  await controller.init();

  // 按用户设置的保留期限，启动时清理过期生成记录（只删记录，不动相册图片）。
  final int keepDays = controller.preferences.keepHistoryDays;
  if (keepDays > 0) {
    try {
      await historyRepo
          .deleteOlderThan(DateTime.now().subtract(Duration(days: keepDays)));
    } catch (_) {}
  }

  final AppServices services = AppServices(
    keyStore: keyStore,
    settingsRepo: settingsRepo,
    providerRepo: providerRepo,
    skillRepo: skillRepo,
    historyRepo: historyRepo,
    registry: registry,
    generationService: generationService,
    queue: queue,
    imageImport: ImageImportService(),
    gallerySaver: const GallerySaver(),
    shareService: const ShareService(),
    controller: controller,
    draft: DraftController(),
  );

  runApp(LenscriptApp(services: services));
}
