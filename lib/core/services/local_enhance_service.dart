import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import '../models/adjust_params.dart';
import '../models/enums.dart';
import '../models/generation_job.dart';
import '../storage/history_repository.dart';
import 'generation_service.dart';

/// 本地图像增强：基础调整（亮度/对比度/饱和度/曝光/色温/锐化/暗角）+
/// 人像美颜（磨皮/美白/红润）。全部离线在 isolate 中处理，原图不被覆盖。
///
/// 算法为原创实现，思路参考开源项目：
/// - gpupixel `BeautyFaceUnitFilter`：肤色概率 + 方差引导磨皮 + 高通锐化 + 美白
/// - OpenPS：Beautify / Adjust 效果分组
/// - PhotoEditor / photofilter：基础滤镜清单
class LocalEnhanceService {
  const LocalEnhanceService();

  /// 预览用：把 [bytes] 限制到 [maxEdge] 长边后应用参数，返回 PNG。
  /// [maxEdge] == 0 表示不缩放。
  Future<Uint8List> render(
    Uint8List bytes,
    AdjustParams params, {
    int maxEdge = 0,
  }) async {
    final Map<String, Object?> args = <String, Object?>{
      'bytes': bytes,
      'maxEdge': maxEdge,
      ...params.toMap(),
    };
    return compute(_renderEntry, args);
  }

  /// 同步渲染（供 isolate 与单元测试复用）。
  static Uint8List renderSync(
    Uint8List bytes,
    AdjustParams params, {
    int maxEdge = 0,
  }) {
    img.Image? image = img.decodeImage(bytes);
    if (image == null) return bytes;
    image = img.bakeOrientation(image);
    if (maxEdge > 0 && math.max(image.width, image.height) > maxEdge) {
      if (image.width >= image.height) {
        image = img.copyResize(image, width: maxEdge, interpolation: img.Interpolation.linear);
      } else {
        image = img.copyResize(image, height: maxEdge, interpolation: img.Interpolation.linear);
      }
    }
    _apply(image, params);
    return img.encodePng(image);
  }

  /// 全分辨率处理并落盘，生成一条可进入「作品 / 结果页」的任务记录。
  Future<GenerationJob> applyAndSave({
    required String sourcePath,
    required AdjustParams params,
    required HistoryRepository history,
    String? parentJobId,
    int maxEdge = 4096,
  }) async {
    final Uint8List input = await File(sourcePath).readAsBytes();
    final Uint8List output = await render(input, params, maxEdge: maxEdge);

    final Directory base = await getApplicationDocumentsDirectory();
    final Directory dir = Directory('${base.path}/outputs');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final String jobId = GenerationService.newJobId();
    final File outFile = File('${dir.path}/$jobId.png');
    await outFile.writeAsBytes(output, flush: true);

    final DateTime now = DateTime.now();
    final GenerationJob job = GenerationJob(
      jobId: jobId,
      createdAt: now,
      updatedAt: now,
      status: JobStatus.succeeded,
      sourceLocalPath: sourcePath,
      resultLocalPath: outFile.path,
      originalPrompt: params.summaryLabel,
      resolvedPrompt: params.summaryLabel,
      adapterProtocol: 'local_enhance',
      modelId: '本地调整引擎',
      supportedOptionsSnapshot: params.toMap(),
      isMock: false,
      parentJobId: parentJobId,
    );
    await history.upsert(job);
    return job;
  }
}

Uint8List _renderEntry(Map<String, Object?> args) {
  final Uint8List bytes = args['bytes'] as Uint8List;
  final int maxEdge = (args['maxEdge'] as int?) ?? 0;
  return LocalEnhanceService.renderSync(bytes, AdjustParams.fromMap(args), maxEdge: maxEdge);
}

int _clamp8(double v) {
  if (v <= 0) return 0;
  if (v >= 255) return 255;
  return v.round();
}

/// 肤色概率的柔化区间权重：落在 [lo,hi] 为 1，超出后按 [feather] 线性衰减到 0。
double _rangeWeight(double v, double lo, double hi, double feather) {
  if (v >= lo && v <= hi) return 1;
  final double d = v < lo ? lo - v : v - hi;
  final double w = 1 - d / feather;
  return w < 0 ? 0 : (w > 1 ? 1 : w);
}

void _apply(img.Image image, AdjustParams p) {
  final int w = image.width;
  final int h = image.height;
  if (w == 0 || h == 0) return;

  final double brightness = p.brightness / 100.0;
  final double contrast = 1.0 + p.contrast / 100.0;
  final double saturation = 1.0 + p.saturation / 100.0;
  final double exposure = p.exposure == 0 ? 1.0 : math.pow(2.0, p.exposure / 100.0).toDouble();
  final double warmth = p.warmth / 100.0;

  // ---- 1) 全局色调：曝光 → 亮度 → 对比度 → 饱和度 → 色温 ----
  final img.Image tone = img.Image.from(image);
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      final img.Pixel c = image.getPixel(x, y);
      double r = c.r.toDouble();
      double g = c.g.toDouble();
      double b = c.b.toDouble();

      if (exposure != 1.0) {
        r *= exposure;
        g *= exposure;
        b *= exposure;
      }
      if (brightness != 0) {
        final double add = brightness * 80.0;
        r += add;
        g += add;
        b += add;
      }
      if (contrast != 1.0) {
        r = (r - 128) * contrast + 128;
        g = (g - 128) * contrast + 128;
        b = (b - 128) * contrast + 128;
      }
      if (saturation != 1.0) {
        final double gray = 0.299 * r + 0.587 * g + 0.114 * b;
        r = gray + (r - gray) * saturation;
        g = gray + (g - gray) * saturation;
        b = gray + (b - gray) * saturation;
      }
      if (warmth != 0) {
        r += warmth * 20.0;
        b -= warmth * 20.0;
      }
      tone.setPixelRgba(x, y, _clamp8(r), _clamp8(g), _clamp8(b), 255);
    }
  }

  // ---- 2) 预计算：磨皮用的模糊图 + 锐化用的模糊图 ----
  img.Image? smoothBlur;
  if (p.smooth > 0) {
    final int radius = (2 + (p.smooth / 100.0) * 6).round().clamp(1, 12).toInt();
    smoothBlur = img.gaussianBlur(img.Image.from(tone), radius: radius);
  }
  img.Image? sharpenBlur;
  if (p.sharpen > 0) {
    sharpenBlur = img.gaussianBlur(img.Image.from(tone), radius: 1);
  }

  final bool needBeauty = p.smooth > 0 || p.whiten > 0 || p.blush > 0;
  final bool needSharpen = sharpenBlur != null;
  final bool needVignette = p.vignette > 0;
  if (!needBeauty && !needSharpen && !needVignette) {
    // 无逐像素后处理，直接写回
    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final img.Pixel c = tone.getPixel(x, y);
        image.setPixelRgba(x, y, c.r, c.g, c.b, 255);
      }
    }
    return;
  }

  final double smoothAmt = p.smooth / 100.0;
  final double whitenAmt = p.whiten / 100.0;
  final double blushAmt = p.blush / 100.0;
  final double sharpenAmt = p.sharpen / 100.0;
  final double vignetteAmt = p.vignette / 100.0;
  const double theta = 0.02; // 方差阈值（归一化亮度方差）
  final double cx = w / 2.0;
  final double cy = h / 2.0;

  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      final img.Pixel c = tone.getPixel(x, y);
      double r = c.r.toDouble();
      double g = c.g.toDouble();
      double b = c.b.toDouble();

      // 高通锐化（全局）
      if (needSharpen) {
        final img.Pixel sb = sharpenBlur.getPixel(x, y);
        r += (c.r - sb.r) * sharpenAmt;
        g += (c.g - sb.g) * sharpenAmt;
        b += (c.b - sb.b) * sharpenAmt;
      }

      // 肤色概率（YCbCr 区间）
      double skin = 1.0;
      final double cb = -0.168736 * c.r - 0.331264 * c.g + 0.5 * c.b + 128.0;
      final double cr = 0.5 * c.r - 0.418688 * c.g - 0.081312 * c.b + 128.0;
      skin *= _rangeWeight(cb, 77, 127, 18);
      skin *= _rangeWeight(cr, 133, 173, 18);
      if (c.r < 40) skin = 0;

      if (skin > 0 && smoothBlur != null) {
        // 3x3 邻域亮度方差，方差越大（边缘/纹理）越少磨皮
        double sum = 0;
        double sum2 = 0;
        int n = 0;
        for (int dy = -1; dy <= 1; dy++) {
          for (int dx = -1; dx <= 1; dx++) {
            final int nx = (x + dx).clamp(0, w - 1).toInt();
            final int ny = (y + dy).clamp(0, h - 1).toInt();
            final img.Pixel np = tone.getPixel(nx, ny);
            final double luma = 0.299 * np.r + 0.587 * np.g + 0.114 * np.b;
            sum += luma;
            sum2 += luma * luma;
            n++;
          }
        }
        final double mean = sum / n;
        final double varN = (sum2 / n - mean * mean) / (255.0 * 255.0);
        final double k = (1 - varN / (varN + theta)) * skin * smoothAmt;
        final img.Pixel bp = smoothBlur.getPixel(x, y);
        r += (bp.r - r) * k;
        g += (bp.g - g) * k;
        b += (bp.b - b) * k;
      }
      if (skin > 0 && whitenAmt > 0) {
        final double t = whitenAmt * 0.4;
        r += (255 - r) * t;
        g += (255 - g) * t;
        b += (255 - b) * t;
      }
      if (skin > 0 && blushAmt > 0) {
        r += 24 * blushAmt;
        g += 6 * blushAmt;
        b += 10 * blushAmt;
      }

      if (needVignette) {
        final double dx = (x - cx) / cx;
        final double dy = (y - cy) / cy;
        final double d2 = dx * dx + dy * dy;
        final double f = 1 - vignetteAmt * 0.6 * (d2 / 2 > 1 ? 1 : d2 / 2);
        r *= f;
        g *= f;
        b *= f;
      }

      image.setPixelRgba(x, y, _clamp8(r), _clamp8(g), _clamp8(b), 255);
    }
  }
}
