import 'package:flutter_test/flutter_test.dart';
import 'package:lenscript/core/storage/settings_repository.dart';

void main() {
  test('AppPreferences 保留上次使用的引擎 id', () {
    final AppPreferences original = const AppPreferences();
    expect(original.lastProviderId, isNull);

    final AppPreferences saved =
        original.copyWith(lastProviderId: 'provider-abc');
    final AppPreferences restored = AppPreferences.fromMap(saved.toMap());
    expect(restored.lastProviderId, 'provider-abc');
  });
}
