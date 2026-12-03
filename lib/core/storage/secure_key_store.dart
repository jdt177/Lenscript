import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// API Key / 敏感凭证的安全存储封装。
/// Android 上使用 Keystore 支持的加密存储；数据库只保存引用（credentialId）。
class SecureKeyStore {
  SecureKeyStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  Future<void> saveKey(String credentialId, String value) async {
    await _storage.write(key: credentialId, value: value);
  }

  Future<String?> readKey(String? credentialId) async {
    if (credentialId == null || credentialId.isEmpty) return null;
    try {
      return await _storage.read(key: credentialId);
    } catch (_) {
      return null;
    }
  }

  Future<void> deleteKey(String credentialId) async {
    try {
      await _storage.delete(key: credentialId);
    } catch (_) {
      // 忽略：删除不存在或平台不可用时静默。
    }
  }
}
