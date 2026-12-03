import 'enums.dart';

/// Provider 配置（普通元数据，绝不含明文 API Key）。
/// 密钥本体存放在 [SecureKeyStore]（Android Keystore 支持的安全存储），
/// 该对象仅保存 [credentialId] 引用。
class ProviderProfile {
  const ProviderProfile({
    required this.id,
    required this.displayName,
    required this.protocolType,
    required this.modelId,
    this.baseUrl = '',
    this.credentialId,
    this.capabilities = const <String>['image_input', 'image_output', 'image_edit'],
    this.settings = const <String, Object?>{},
    this.isDefault = false,
    this.enabled = true,
    this.lastCheckedAt,
    this.lastCheckOk,
    this.lastCheckMessage,
  });

  final String id;
  final String displayName;
  final ProtocolType protocolType;
  final String modelId;
  final String baseUrl;

  /// 秘钥引用（仅当协议需要凭证时有值）。
  final String? credentialId;

  final List<String> capabilities;
  final Map<String, Object?> settings;
  final bool isDefault;
  final bool enabled;

  final DateTime? lastCheckedAt;
  final bool? lastCheckOk;
  final String? lastCheckMessage;

  bool get hasCapabilityImageEdit => capabilities.contains('image_edit');
  bool get hasCapabilityImageInput => capabilities.contains('image_input');
  bool get hasCapabilityImageOutput => capabilities.contains('image_output');

  ProviderProfile copyWith({
    String? displayName,
    ProtocolType? protocolType,
    String? modelId,
    String? baseUrl,
    String? credentialId,
    List<String>? capabilities,
    Map<String, Object?>? settings,
    bool? isDefault,
    bool? enabled,
    DateTime? lastCheckedAt,
    bool? lastCheckOk,
    String? lastCheckMessage,
  }) {
    return ProviderProfile(
      id: id,
      displayName: displayName ?? this.displayName,
      protocolType: protocolType ?? this.protocolType,
      modelId: modelId ?? this.modelId,
      baseUrl: baseUrl ?? this.baseUrl,
      credentialId: credentialId ?? this.credentialId,
      capabilities: capabilities ?? this.capabilities,
      settings: settings ?? this.settings,
      isDefault: isDefault ?? this.isDefault,
      enabled: enabled ?? this.enabled,
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
      lastCheckOk: lastCheckOk ?? this.lastCheckOk,
      lastCheckMessage: lastCheckMessage ?? this.lastCheckMessage,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'displayName': displayName,
        'protocolType': protocolType.id,
        'modelId': modelId,
        'baseUrl': baseUrl,
        'credentialId': credentialId,
        'capabilities': capabilities,
        'settings': settings,
        'isDefault': isDefault,
        'enabled': enabled,
        'lastCheckedAt': lastCheckedAt?.toIso8601String(),
        'lastCheckOk': lastCheckOk,
        'lastCheckMessage': lastCheckMessage,
      };

  static ProviderProfile fromMap(Map<String, Object?> map) {
    return ProviderProfile(
      id: map['id'] as String,
      displayName: (map['displayName'] as String?) ?? '未命名',
      protocolType: ProtocolTypeX.fromId((map['protocolType'] as String?) ?? 'mock'),
      modelId: (map['modelId'] as String?) ?? '',
      baseUrl: (map['baseUrl'] as String?) ?? '',
      credentialId: map['credentialId'] as String?,
      capabilities: (map['capabilities'] as List<Object?>?)
              ?.map((e) => e.toString())
              .toList() ??
          const <String>[],
      settings: (map['settings'] as Map?)?.cast<String, Object?>() ?? const <String, Object?>{},
      isDefault: (map['isDefault'] as bool?) ?? false,
      enabled: (map['enabled'] as bool?) ?? true,
      lastCheckedAt: map['lastCheckedAt'] != null
          ? DateTime.tryParse(map['lastCheckedAt'] as String)
          : null,
      lastCheckOk: map['lastCheckOk'] as bool?,
      lastCheckMessage: map['lastCheckMessage'] as String?,
    );
  }
}
