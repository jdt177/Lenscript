import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// 发送前处理：只压缩画质把体积降到 10MB 限制以内，**不改变分辨率、不改变宽高比例**。
/// 若原图本身未超限，则原样返回（完全无损）。
class ImagePreprocessor {
  const ImagePreprocessor();

  /// 目标体积上限。服务端限制为 10MiB（10485760 字节），这里留一点余量。
  static const int _targetBytes = 9 * 1024 * 1024;
  static Future<void> _compressionTail = Future<void>.value();

  Future<String> prepareForUpload(String sourcePath, {int quality = 92}) async {
    final File src = File(sourcePath);
    try {
      // 未超限的原图无需在上传前额外读取到内存。
      if (await src.length() <= _targetBytes) return sourcePath;
    } on FileSystemException {
      return sourcePath;
    }

    // 大图解码的内存远大于压缩文件体积，避免并发启动多个高内存编码器。
    final Future<void> previous = _compressionTail;
    final Completer<void> finished = Completer<void>();
    _compressionTail = finished.future;
    Uint8List? out;
    try {
      await previous;
      final Uint8List bytes = await src.readAsBytes();
      out = await Isolate.run(() => _compress(bytes, quality));
    } catch (_) {
      // 解码失败（如 HEIC）时原样返回，让上层照常尝试。
      return sourcePath;
    } finally {
      finished.complete();
    }
    if (out == null || out.isEmpty) {
      return sourcePath;
    }
    final Directory dir = await getTemporaryDirectory();
    final File dst = File(
      '${dir.path}/lenscript_upload_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    await dst.writeAsBytes(out, flush: true);
    return dst.path;
  }

  /// 将多张输入图拼成一张参考图（从左到右、从上到下编号 1..N）。
  /// 适配所有原本只接收单张图的图像编辑 API，让模型能同时看到全部照片。
  Future<String> composeContactSheet(
    List<String> paths, {
    int cell = 900,
    int gap = 24,
  }) async {
    final List<Uint8List> bytes = <Uint8List>[];
    for (final String p in paths) {
      try {
        bytes.add(await File(p).readAsBytes());
      } catch (_) {
        // 单张读取失败时跳过，不阻断其余照片。
      }
    }
    if (bytes.isEmpty) {
      throw const FileSystemException('没有可用的输入图片');
    }
    final Uint8List out = await Isolate.run(
      () => _compose(bytes, cell: cell, gap: gap),
    );
    final Directory dir = await getTemporaryDirectory();
    final File dst = File(
      '${dir.path}/lenscript_multi_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    await dst.writeAsBytes(out, flush: true);
    return dst.path;
  }

  static Uint8List _compose(List<Uint8List> bytes, {required int cell, required int gap}) {
    final List<img.Image> images = <img.Image>[];
    for (final Uint8List b in bytes) {
      final img.Image? decoded = img.decodeImage(b);
      if (decoded != null) images.add(img.bakeOrientation(decoded));
    }
    if (images.isEmpty) {
      throw const FormatException('无法解码输入图片');
    }
    final int cols = images.length <= 2 ? images.length : (images.length <= 4 ? 2 : 3);
    final int rows = (images.length / cols).ceil();
    final int width = cols * cell + (cols - 1) * gap;
    final int height = rows * cell + (rows - 1) * gap;
    final img.Image canvas = img.Image(width: width, height: height, numChannels: 3);
    img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
    for (int i = 0; i < images.length; i++) {
      final img.Image src = images[i];
      final double scale = math.min(cell / src.width, cell / src.height);
      final int w = math.max(1, (src.width * scale).round());
      final int h = math.max(1, (src.height * scale).round());
      final img.Image resized = img.copyResize(src, width: w, height: h);
      final int col = i % cols;
      final int row = i ~/ cols;
      final int x = col * cell + (cell - w) ~/ 2;
      final int y = row * cell + (cell - h) ~/ 2;
      img.compositeImage(canvas, resized, dstX: x, dstY: y);
    }
    return img.encodeJpg(canvas, quality: 90);
  }

  /// 仅重新编码为 JPEG 并逐步降低质量直到小于目标体积；**不做任何缩放**。
  static Uint8List? _compress(Uint8List bytes, int quality) {
    final img.Image? decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    // 仅按 EXIF 摆正方向（像素宽高不变、比例不变），绝不缩放。
    final img.Image image = img.bakeOrientation(decoded);
    int q = quality;
    Uint8List out = img.encodeJpg(image, quality: q);
    while (out.length > _targetBytes && q > 30) {
      q -= 8;
      out = img.encodeJpg(image, quality: q);
    }
    return out;
  }
}
