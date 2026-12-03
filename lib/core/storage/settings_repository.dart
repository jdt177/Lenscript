import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 生成偏好（仅展示/传递当前协议真正支持的参数）。
class AppPreferences {
  const AppPreferences({
    this.quality = 'auto',
    this.outputFormat = 'png',
    this.timeoutSeconds = 180,
    this.maxUploadEdge = 2048,
    this.keepHistoryDays = 90,
    this.themeMode = 'dark',
    this.lastProviderId,
    this.privacyConsentTarget,
    this.onboardingDone = false,
  });

  final String quality;
  final String outputFormat;
  final int timeoutSeconds;
  final int maxUploadEdge;
  final int keepHistoryDays;

  /// 主题模式：dark / light / system。
  final String themeMode;

  /// 最近一次生成使用的 Provider id；优先于默认引擎，删除后自动回退默认。
  final String? lastProviderId;

  /// 已同意的上传来源（HTTP origin 与适配器协议）。
  final String? privacyConsentTarget;
  final bool onboardingDone;

  AppPreferences copyWith({
    String? quality,
    String? outputFormat,
    int? timeoutSeconds,
    int? maxUploadEdge,
    int? keepHistoryDays,
    String? themeMode,
    String? lastProviderId,
    String? privacyConsentTarget,
    bool? onboardingDone,
  }) {
    return AppPreferences(
      quality: quality ?? this.quality,
      outputFormat: outputFormat ?? this.outputFormat,
      timeoutSeconds: timeoutSeconds ?? this.timeoutSeconds,
      maxUploadEdge: maxUploadEdge ?? this.maxUploadEdge,
      keepHistoryDays: keepHistoryDays ?? this.keepHistoryDays,
      themeMode: themeMode ?? this.themeMode,
      lastProviderId: lastProviderId ?? this.lastProviderId,
      privacyConsentTarget: privacyConsentTarget ?? this.privacyConsentTarget,
      onboardingDone: onboardingDone ?? this.onboardingDone,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'quality': quality,
        'outputFormat': outputFormat,
        'timeoutSeconds': timeoutSeconds,
        'maxUploadEdge': maxUploadEdge,
        'keepHistoryDays': keepHistoryDays,
        'themeMode': themeMode,
        'lastProviderId': lastProviderId,
        'privacyConsentTarget': privacyConsentTarget,
        'onboardingDone': onboardingDone,
      };

  static AppPreferences fromMap(Map<String, Object?> m) => AppPreferences(
        quality: (m['quality'] as String?) ?? 'auto',
        outputFormat: (m['outputFormat'] as String?) ?? 'png',
        timeoutSeconds: (m['timeoutSeconds'] as int?) ?? 180,
        maxUploadEdge: (m['maxUploadEdge'] as int?) ?? 2048,
        keepHistoryDays: (m['keepHistoryDays'] as int?) ?? 90,
        themeMode: (m['themeMode'] as String?) ?? 'dark',
        lastProviderId: m['lastProviderId'] as String?,
        privacyConsentTarget: m['privacyConsentTarget'] as String?,
        onboardingDone: (m['onboardingDone'] as bool?) ?? false,
      );
}

class SettingsRepository {
  SettingsRepository({SharedPreferences? prefs}) : _prefsOverride = prefs;

  final SharedPreferences? _prefsOverride;
  static const String _prefsKey = 'lenscript.preferences.v1';
  static const String _favoritesKey = 'lenscript.favorite_skills.v1';

  Future<SharedPreferences> get _prefs async =>
      _prefsOverride ?? await SharedPreferences.getInstance();

  Future<AppPreferences> load() async {
    final prefs = await _prefs;
    final String? raw = prefs.getString(_prefsKey);
    if (raw == null) return const AppPreferences();
    try {
      return AppPreferences.fromMap(jsonDecode(raw) as Map<String, Object?>);
    } catch (_) {
      return const AppPreferences();
    }
  }

  Future<void> save(AppPreferences value) async {
    final prefs = await _prefs;
    await prefs.setString(_prefsKey, jsonEncode(value.toMap()));
  }

  Future<Set<String>> loadFavorites() async {
    final prefs = await _prefs;
    return (prefs.getStringList(_favoritesKey) ?? const <String>[]).toSet();
  }

  Future<void> saveFavorites(Set<String> ids) async {
    final prefs = await _prefs;
    await prefs.setStringList(_favoritesKey, ids.toList());
  }
}
