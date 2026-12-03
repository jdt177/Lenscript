import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:exif/exif.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'working_copy_cleanup.dart';

class ImportedImage {
  const ImportedImage({
    required this.path,
    required this.width,
    required this.height,
    required this.bytes,
    required this.format,
    this.captureDate,
  });

  final String path;
  final int width;
  final int height;
  final int bytes;
  final String format;

  /// 从 EXIF 读取到的拍摄时间（可能为空）。
  final DateTime? captureDate;

  String get resolutionLabel => '$width × $height';
  String get sizeLabel {
    final double kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(0)} KB';
    return '${(kb / 1024).toStringAsFixed(2)} MB';
  }
}

/// 图片导入：优先 Android 系统照片选择器（低权限），导入后复制为 App 私有工作副本，
/// 原图保持不变。EXIF 旋转与超大像素在此读取并暴露给 UI。
class ImageImportService {
  ImageImportService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;
  final WorkingCopyCleanup workingCopyCleanup = WorkingCopyCleanup();

  Future<Directory> workingCopyDirectory() async {
    final Directory base = await getApplicationDocumentsDirectory();
    return Directory('${base.path}/input');
  }

  Future<Directory> _inputDir() async {
    final Directory dir = await workingCopyDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<ImportedImage> importAsset(String assetPath) async {    final ByteData data = await rootBundle.load(assetPath);
    final Directory dir = await _inputDir();
    final String name = 'asset_${DateTime.now().microsecondsSinceEpoch}.img';
    final File dest = File('${dir.path}/$name');
    return workingCopyCleanup.protectImports((protect) async {
      protect(dest.path);
      await dest.writeAsBytes(data.buffer.asUint8List(), flush: true);
      return _describe(dest);
    });
  }

  /// 从系统相册选一张。返回 null 表示用户取消。
  Future<ImportedImage?> pickFromGallery() async {
    final XFile? picked = await _picker.pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (picked == null) return null;
    final Directory dir = await _inputDir();
    final String ext = _extOf(picked.path);
    final String name = 'pick_${DateTime.now().microsecondsSinceEpoch}.$ext';
    final File dest = File('${dir.path}/$name');
    // 复制为私有工作副本，避免临时 URI 授权失效。
    return workingCopyCleanup.protectImports((protect) async {
      protect(dest.path);
      await File(picked.path).copy(dest.path);
      return _describe(dest);
    });
  }

  /// 从系统相册选多张（批量处理）。返回空列表表示取消。
  Future<List<ImportedImage>> pickMultipleFromGallery({required int limit}) async {
    final List<XFile> picked = await _picker.pickMultiImage(
      requestFullMetadata: false,
      limit: limit,
    );
    if (picked.length > limit) {
      throw FormatException('每批最多选择 $limit 张，请重新选择。');
    }
    if (picked.isEmpty) return const <ImportedImage>[];
    final Directory dir = await _inputDir();
    return workingCopyCleanup.protectImports((protect) async {
      final List<ImportedImage> out = <ImportedImage>[];
      int seq = 0;
      for (final XFile x in picked) {
        final String ext = _extOf(x.path);
        final String name =
            'batch_${DateTime.now().microsecondsSinceEpoch}_${seq++}.$ext';
        final File dest = File('${dir.path}/$name');
        protect(dest.path);
        await File(x.path).copy(dest.path);
        out.add(await _describe(dest));
      }
      return out;
    });
  }

  String _extOf(String path) {
    final int dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) return 'jpg';
    return path.substring(dot + 1).toLowerCase();
  }

  /// 针对已存在的本地文件（如生成结果）构造 [ImportedImage]（用于「重新编辑」）。
  Future<ImportedImage> describeFile(String path) => _describe(File(path));

  Future<ImportedImage> _describe(File file) async {
    final Uint8List bytes = await file.readAsBytes();
    int w = 0;
    int h = 0;
    String format = _extOf(file.path).toUpperCase();
    DateTime? captureDate;
    try {
      // 仅解析头部获取尺寸，避免全量解码大图。
      final img.Image? decoded = img.decodeImage(bytes);
      if (decoded != null) {
        w = decoded.width;
        h = decoded.height;
      }
    } catch (_) {
      // 解码失败时不阻断导入，UI 仍可提示无法预览。
    }
    try {
      final Map<String, IfdTag> tags = await readExifFromBytes(bytes);
      final String? raw =
          tags['EXIF DateTimeOriginal']?.printable ?? tags['Image DateTime']?.printable;
      captureDate = _parseExifDate(raw);
    } catch (_) {
      // 无 EXIF 或格式不支持时不阻断。
    }
    return ImportedImage(
      path: file.path,
      width: w,
      height: h,
      bytes: bytes.length,
      format: format.toUpperCase(),
      captureDate: captureDate,
    );
  }

  /// 解析 EXIF 日期（形如 `2026:11:23 15:04:05`）。
  static DateTime? _parseExifDate(String? raw) {
    if (raw == null) return null;
    final String s = raw.trim();
    final RegExpMatch? full =
        RegExp(r'^(\d{4}):(\d{2}):(\d{2})[ T](\d{2}):(\d{2}):(\d{2})').firstMatch(s);
    if (full != null) {
      return DateTime(
        int.parse(full.group(1)!),
        int.parse(full.group(2)!),
        int.parse(full.group(3)!),
        int.parse(full.group(4)!),
        int.parse(full.group(5)!),
        int.parse(full.group(6)!),
      );
    }
    final RegExpMatch? day =
        RegExp(r'^(\d{4})[:\-](\d{2})[:\-](\d{2})').firstMatch(s);
    if (day != null) {
      return DateTime(
        int.parse(day.group(1)!),
        int.parse(day.group(2)!),
        int.parse(day.group(3)!),
      );
    }
    return null;
  }
}
