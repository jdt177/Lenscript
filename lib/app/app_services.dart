import 'package:flutter/widgets.dart';

import '../core/media/gallery_saver.dart';
import '../core/media/image_import_service.dart';
import '../core/media/share_service.dart';
import '../core/providers/provider_registry.dart';
import '../core/services/generation_service.dart';
import '../core/services/generation_queue.dart';
import '../core/storage/history_repository.dart';
import '../core/storage/provider_repository.dart';
import '../core/storage/secure_key_store.dart';
import '../core/storage/settings_repository.dart';
import '../core/storage/skill_repository.dart';
import 'app_controller.dart';
import 'draft_controller.dart';

/// 应用级依赖容器（MVVM 的 Model/Service 层入口）。
class AppServices {
  AppServices({
    required this.keyStore,
    required this.settingsRepo,
    required this.providerRepo,
    required this.skillRepo,
    required this.historyRepo,
    required this.registry,
    required this.generationService,
    required this.queue,
    required this.imageImport,
    required this.gallerySaver,
    required this.shareService,
    required this.controller,
    required this.draft,
  });

  final SecureKeyStore keyStore;
  final SettingsRepository settingsRepo;
  final ProviderRepository providerRepo;
  final SkillRepository skillRepo;
  final HistoryRepository historyRepo;
  final ProviderRegistry registry;
  final GenerationService generationService;
  final GenerationQueueController queue;
  final ImageImportService imageImport;
  final GallerySaver gallerySaver;
  final ShareService shareService;
  final AppController controller;
  final DraftController draft;
}

/// 通过 InheritedWidget 向下暴露 [AppServices]。
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) {
    final AppScope? scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope 未找到：请确认页面位于 LenscriptApp 之下');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => services != oldWidget.services;
}
