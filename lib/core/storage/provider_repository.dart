import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/provider_profile.dart';
import 'secure_key_store.dart';

/// Provider 元数据 + 安全凭证的仓库。
/// 元数据（不含 Key）存 SharedPreferences；Key 只进 [SecureKeyStore]。
class ProviderRepository {
  ProviderRepository({required SecureKeyStore keyStore, SharedPreferences? prefs})
      : _keyStore = keyStore,
        _prefsOverride = prefs;

  final SecureKeyStore _keyStore;
  final SharedPreferences? _prefsOverride;
  static const String _listKey = 'lenscript.providers.v1';

  Future<SharedPreferences> get _prefs async =>
      _prefsOverride ?? await SharedPreferences.getInstance();

  Future<List<ProviderProfile>> loadAll() async {
    final prefs = await _prefs;
    final String? raw = prefs.getString(_listKey);
    if (raw == null) return <ProviderProfile>[];
    try {
      final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => ProviderProfile.fromMap((e as Map).cast<String, Object?>()))
          .toList();
    } catch (_) {
      return <ProviderProfile>[];
    }
  }

  Future<void> _persist(List<ProviderProfile> providers) async {
    final prefs = await _prefs;
    await prefs.setString(
      _listKey,
      jsonEncode(providers.map((p) => p.toMap()).toList()),
    );
  }

  Future<void> save(ProviderProfile profile, {String? apiKey}) async {
    final List<ProviderProfile> all = await loadAll();
    final int idx = all.indexWhere((p) => p.id == profile.id);
    if (idx >= 0) {
      all[idx] = profile;
    } else {
      all.add(profile);
    }
    // 若设为默认，清除其它默认标记。
    if (profile.isDefault) {
      for (int i = 0; i < all.length; i++) {
        if (all[i].id != profile.id && all[i].isDefault) {
          all[i] = all[i].copyWith(isDefault: false);
        }
      }
    }
    await _persist(all);
    if (apiKey != null && profile.credentialId != null && apiKey.isNotEmpty) {
      await _keyStore.saveKey(profile.credentialId!, apiKey);
    }
  }

  Future<void> delete(String id) async {
    final List<ProviderProfile> all = await loadAll();
    final int idx = all.indexWhere((p) => p.id == id);
    if (idx >= 0) {
      final ProviderProfile removed = all.removeAt(idx);
      if (removed.credentialId != null) {
        await _keyStore.deleteKey(removed.credentialId!);
      }
      await _persist(all);
    }
  }

  Future<void> setDefault(String id) async {
    final List<ProviderProfile> all = await loadAll();
    for (int i = 0; i < all.length; i++) {
      all[i] = all[i].copyWith(isDefault: all[i].id == id);
    }
    await _persist(all);
  }

  Future<ProviderProfile?> defaultOrFirst() async {
    final List<ProviderProfile> all = await loadAll();
    if (all.isEmpty) return null;
    return all.firstWhere((p) => p.isDefault, orElse: () => all.first);
  }

  Future<bool> hasCredential(ProviderProfile profile) async {
    if (profile.credentialId == null) return false;
    final String? key = await _keyStore.readKey(profile.credentialId);
    return key != null && key.isNotEmpty;
  }
}
