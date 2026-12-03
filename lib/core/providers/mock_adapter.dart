import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../models/provider_profile.dart';
import 'image_edit_adapter.dart';

/// 离线 Mock 适配器：不联网，对输入图做一次本地暖色调 + 对比度示意处理，
/// 用于在无网络时演示完整 UI / 历史链路。结果必须在 UI 明确标注「Mock 示意」，
/// 绝不能冒充真实模型输出。
class MockImageEditAdapter implements ImageEditAdapter {
  const MockImageEditAdapter();

  @override
  String get protocolId => 'mock';

  @override
  Future<ConnectionTestResult> checkConnection(ProviderProfile profile) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return const ConnectionTestResult(ok: true, message: 'Mock 适配器无需联网，始终可用。');
  }

  @override
  Future<EditResult> editImage(
    EditRequest request, {
    required ProviderProfile profile,
    required CancelToken cancelToken,
  }) async {
    await cancelToken.delay(const Duration(milliseconds: 900));

    final File input = File(request.inputImagePath);
    if (!await input.exists()) {
      throw AdapterException('input_unreadable', '原图无法读取，请重新选择照片。');
    }
    final Uint8List raw = await input.readAsBytes();
    cancelToken.throwIfCancelled();
    final img.Image? decoded = img.decodeImage(raw);
    if (decoded == null) {
      throw AdapterException('decode_failed', '无法解码图片格式。');
    }

    // 限制处理尺寸，避免大图 OOM。
    img.Image working = decoded;
    if (working.width > 1280 || working.height > 1280) {
      working = img.copyResize(
        working,
        width: working.width >= working.height ? 1280 : null,
        height: working.height > working.width ? 1280 : null,
        interpolation: img.Interpolation.average,
      );
    }

    // 轻微暖色调 + 对比度示意（本地算法，非模型效果）。
    final img.Image adjusted = img.adjustColor(
      working,
      contrast: 1.06,
      saturation: 1.08,
      brightness: 1.02,
    );

    final Uint8List out = Uint8List.fromList(img.encodePng(adjusted, level: 6));
    return EditResult(bytes: out, mimeType: 'image/png');
  }
}
