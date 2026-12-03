import 'dart:io';

import 'package:gal/gal.dart';

/// 将结果图片保存到系统相册（MediaStore / 系统媒体接口）。
/// gal 3.x 在 putImage 时自动申请所需权限。
class GallerySaver {
  const GallerySaver();

  Future<String> save(String filePath, {String? album}) async {
    final File f = File(filePath);
    if (!await f.exists()) {
      throw const GallerySaveException('结果文件不存在，无法保存。');
    }
    try {
      await Gal.putImage(filePath, album: album ?? 'Lenscript');
      return '已保存到系统相册（${album ?? 'Lenscript'}）。';
    } on GalException catch (e) {
      throw GallerySaveException('保存失败：${e.type.message}');
    }
  }
}

class GallerySaveException implements Exception {
  const GallerySaveException(this.message);
  final String message;
  @override
  String toString() => message;
}
