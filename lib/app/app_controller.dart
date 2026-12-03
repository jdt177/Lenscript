import 'package:flutter/foundation.dart';

import '../core/models/enums.dart';
import '../core/models/provider_profile.dart';
import '../core/storage/provider_repository.dart';
import '../core/storage/settings_repository.dart';
import '../core/storage/skill_repository.dart';

/// 全局应用状态（偏好 / Provider 列表 / 收藏）。MVVM：View 订阅，Controller 改数据。
class AppController extends ChangeNotifier {
  AppController({
    required SettingsRepository settingsRepo,
    required ProviderRepository providerRepo,
    required SkillRepository skillRepo,
    AppPreferences? initialPreferences,
    List<ProviderProfile>? initialProviders,
    Set<String>? initialFavorites,
    bool initialized = false,
  })  : _settingsRepo = settingsRepo,
        _providerRepo = providerRepo,
        _skillRepo = skillRepo,
        _preferences = initialPreferences ?? const AppPreferences(),
        _providers = initialProviders ?? <ProviderProfile>[],
        _favorites = initialFavorites ?? <String>{},
        _initialized = initialized;

  final SettingsRepository _settingsRepo;
  final ProviderRepository _providerRepo;
  final SkillRepository _skillRepo;

  AppPreferences _preferences;
  List<ProviderProfile> _providers;
  Set<String> _favorites;
  bool _initialized;

  AppPreferences get preferences => _preferences;
  List<ProviderProfile> get providers => List<ProviderProfile>.unmodifiable(_providers);
  Set<String> get favorites => Set<String>.unmodifiable(_favorites);
  bool get initialized => _initialized;

  ProviderProfile? get defaultProvider {
    if (_providers.isEmpty) return null;
    for (final ProviderProfile p in _providers) {
      if (p.isDefault) return p;
    }
    return _providers.first;
  }

  /// 生成时使用的引擎：优先上次实际使用的，其次设置里的默认引擎。
  ProviderProfile? get preferredProvider {
    final ProviderProfile? last = providerById(_preferences.lastProviderId);
    if (last != null && last.enabled) return last;
    return defaultProvider;
  }

  /// 记住最近一次生成使用的引擎（下次「自动」会沿用它）。
  Future<void> rememberEngine(String providerId) async {
    if (_preferences.lastProviderId == providerId) return;
    await savePreferences(_preferences.copyWith(lastProviderId: providerId));
  }

  bool isFavorite(String skillId) => _favorites.contains(skillId);

  bool get hasUsableProvider {
    final ProviderProfile? p = defaultProvider;
    return p != null && p.enabled;
  }

  Future<void> init() async {
    try {
      _preferences = await _settingsRepo.load();
      _providers = await _providerRepo.loadAll();
      _favorites = await _settingsRepo.loadFavorites();
    } catch (_) {
      // 首次运行或平台不可用时使用默认值。
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> savePreferences(AppPreferences value) async {
    _preferences = value;
    notifyListeners();
    await _settingsRepo.save(value);
  }

  Future<void> upsertProvider(ProviderProfile profile, {String? apiKey}) async {
    await _providerRepo.save(profile, apiKey: apiKey);
    _providers = await _providerRepo.loadAll();
    notifyListeners();
  }

  Future<void> deleteProvider(String id) async {
    await _providerRepo.delete(id);
    _providers = await _providerRepo.loadAll();
    notifyListeners();
  }

  Future<void> setDefaultProvider(String id) async {
    await _providerRepo.setDefault(id);
    _providers = await _providerRepo.loadAll();
    // 手动设默认后，下次「自动」也直接使用它，避免上次引擎覆盖新默认。
    await savePreferences(_preferences.copyWith(lastProviderId: id));
    notifyListeners();
  }

  Future<void> toggleFavorite(String skillId) async {
    final Set<String> next = Set<String>.from(_favorites);
    if (next.contains(skillId)) {
      next.remove(skillId);
    } else {
      next.add(skillId);
    }
    await _skillRepo.toggleFavorite(skillId, next.contains(skillId));
    _favorites = next;
    notifyListeners();
  }

  /// 供设置页做连接检查后回写状态。
  Future<void> touchProviderCheck(
    ProviderProfile profile, {
    required bool ok,
    required String message,
  }) async {
    final ProviderProfile updated = profile.copyWith(
      lastCheckedAt: DateTime.now(),
      lastCheckOk: ok,
      lastCheckMessage: message,
    );
    await _providerRepo.save(updated);
    _providers = await _providerRepo.loadAll();
    notifyListeners();
  }

  ProviderProfile? providerById(String? id) {
    if (id == null) return null;
    for (final ProviderProfile p in _providers) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<bool> providerHasCredential(ProviderProfile p) => _providerRepo.hasCredential(p);

  /// 便于测试/预览：直接注入状态。
  @visibleForTesting
  void debugSet({
    AppPreferences? preferences,
    List<ProviderProfile>? providers,
    Set<String>? favorites,
  }) {
    if (preferences != null) _preferences = preferences;
    if (providers != null) _providers = providers;
    if (favorites != null) _favorites = favorites;
    _initialized = true;
    notifyListeners();
  }

  /// 生成一个尚未落库的 Provider 草稿（UUID 由时间与随机生成，避免额外依赖）。
  static String newProviderId() =>
      'provider_${DateTime.now().microsecondsSinceEpoch}';

  static String credentialIdFor(String providerId) => 'cred_$providerId';

  static ProtocolType fallbackProtocol() => ProtocolType.mock;
}
