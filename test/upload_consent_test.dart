import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lenscript/app/app_controller.dart';
import 'package:lenscript/core/models/enums.dart';
import 'package:lenscript/core/models/provider_profile.dart';
import 'package:lenscript/core/services/upload_consent.dart';
import 'package:lenscript/core/storage/provider_repository.dart';
import 'package:lenscript/core/storage/secure_key_store.dart';
import 'package:lenscript/core/storage/settings_repository.dart';
import 'package:lenscript/core/storage/skill_repository.dart';

const ProviderProfile _provider = ProviderProfile(
  id: 'test-provider',
  displayName: '测试引擎',
  protocolType: ProtocolType.openaiImages,
  modelId: 'test-model',
  baseUrl: 'https://images.example.test/v1',
  credentialId: 'test-credential',
);

class _TestKeyStore extends SecureKeyStore {
  @override
  Future<String?> readKey(String? credentialId) async => 'test-only-key';
}

void main() {
  test('授权键匹配标准化 origin 和协议', () {
    final String key = UploadConsentTarget.forProvider(_provider)!.key;
    expect(key, 'openai_images https://images.example.test');
    expect(
      UploadConsentTarget.forProvider(
        _provider.copyWith(baseUrl: 'https://IMAGES.example.test:443/other'),
      )!.key,
      key,
    );
    for (final ProviderProfile changed in <ProviderProfile>[
      _provider.copyWith(baseUrl: 'https://images.example.test:8443/v1'),
      _provider.copyWith(baseUrl: 'http://images.example.test/v1'),
      _provider.copyWith(baseUrl: 'https://other.example.test/v1'),
      _provider.copyWith(protocolType: ProtocolType.azureOpenai),
    ]) {
      expect(UploadConsentTarget.forProvider(changed)!.key, isNot(key));
    }
  });

  test('传统 host 授权需要重新确认，其他偏好可正常读取', () {
    final AppPreferences legacy = AppPreferences.fromMap(<String, Object?>{
      'privacyConsentHost': 'images.example.test',
      'quality': 'high',
    });
    expect(legacy.quality, 'high');
    expect(legacy.privacyConsentTarget, isNull);

    final String key = UploadConsentTarget.forProvider(_provider)!.key;
    final AppPreferences confirmed = legacy.copyWith(privacyConsentTarget: key);
    expect(AppPreferences.fromMap(confirmed.toMap()).privacyConsentTarget, key);
  });

  test('无效的配置 URL 无法生成授权键', () {
    for (final String url in <String>[
      '',
      'images.example.test/v1',
      'https:/v1',
      'https://user@images.example.test/v1',
      'https://images.example.test/v1?token=ignored',
      'https://images.example.test/v1#anchor',
      'https://images.example.test:65536/v1',
    ]) {
      expect(UploadConsentTarget.forProvider(_provider.copyWith(baseUrl: url)), isNull);
    }
  });

  testWidgets('取消上传不放行，确认后才保存并复用授权', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SettingsRepository settings = SettingsRepository();
    final AppController controller = AppController(
      settingsRepo: settings,
      providerRepo: ProviderRepository(keyStore: _TestKeyStore()),
      skillRepo: SkillRepository(settings: settings),
    );
    addTearDown(controller.dispose);

    int permitted = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => FilledButton(
        onPressed: () async {
          final ProviderProfile? allowed = await prepareImageUpload(
            context,
            controller: controller,
            provider: _provider,
            imageCount: 3,
          );
          if (allowed != null) permitted++;
        },
        child: const Text('提交'),
      ),
    ))));

    await tester.tap(find.text('提交'));
    await tester.pumpAndSettle();
    expect(find.textContaining('3 张图片'), findsOneWidget);
    expect(find.textContaining('https://images.example.test'), findsOneWidget);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(permitted, 0);
    expect(controller.preferences.privacyConsentTarget, isNull);

    await tester.tap(find.text('提交'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('我已知晓并继续'));
    await tester.pumpAndSettle();
    expect(permitted, 1);
    expect(controller.preferences.privacyConsentTarget, UploadConsentTarget.forProvider(_provider)!.key);

    await tester.tap(find.text('提交'));
    await tester.pumpAndSettle();
    expect(find.text('发送图片前请确认'), findsNothing);
    expect(permitted, 2);
  });
}
