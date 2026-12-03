import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lenscript/core/models/adjust_params.dart';
import 'package:lenscript/core/services/local_enhance_service.dart';

void main() {
  test('AdjustParams identity / hasAdjustments / summaryLabel', () {
    expect(AdjustParams.identity.isIdentity, isTrue);

    const AdjustParams p = AdjustParams(brightness: 20, smooth: 30, whiten: 10);
    expect(p.hasAdjustments, isTrue);
    expect(p.hasBeauty, isTrue);
    expect(p.isIdentity, isFalse);

    final String label = p.summaryLabel;
    expect(label.contains('亮度+20'), isTrue);
    expect(label.contains('磨皮'), isTrue);
    expect(label.contains('美白'), isTrue);
  });

  test('AdjustParams copyWith + toMap/fromMap round-trip', () {
    const AdjustParams a = AdjustParams(brightness: 12, contrast: -8);
    final AdjustParams b = a.copyWith(smooth: 40);
    expect(b.brightness, 12);
    expect(b.contrast, -8);
    expect(b.smooth, 40);

    final AdjustParams restored = AdjustParams.fromMap(b.toMap());
    expect(restored.brightness, 12);
    expect(restored.contrast, -8);
    expect(restored.smooth, 40);
  });

  test('renderSync identity 保持尺寸且不改像素', () {
    final img.Image src = img.Image(width: 8, height: 6);
    img.fill(src, color: img.ColorRgb8(120, 120, 120));
    final Uint8List bytes = Uint8List.fromList(img.encodePng(src));

    final Uint8List out = LocalEnhanceService.renderSync(bytes, AdjustParams.identity);
    final img.Image decoded = img.decodeImage(out)!;
    expect(decoded.width, 8);
    expect(decoded.height, 6);
    final img.Pixel px = decoded.getPixel(4, 3);
    expect(px.r, 120);
  });

  test('renderSync 提升亮度', () {
    final img.Image src = img.Image(width: 8, height: 6);
    img.fill(src, color: img.ColorRgb8(120, 120, 120));
    final Uint8List bytes = Uint8List.fromList(img.encodePng(src));

    final Uint8List out =
        LocalEnhanceService.renderSync(bytes, const AdjustParams(brightness: 40));
    final img.Image decoded = img.decodeImage(out)!;
    expect(decoded.width, 8);
    expect(decoded.height, 6);
    final img.Pixel px = decoded.getPixel(4, 3);
    expect(px.r, greaterThan(120));
  });
}
