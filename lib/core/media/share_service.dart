import 'dart:io';

import 'package:share_plus/share_plus.dart';

/// 通过系统分享面板分享结果图片。
class ShareService {
  const ShareService();

  Future<void> shareImage(String filePath, {String? text}) async {
    if (!await File(filePath).exists()) {
      throw Exception('结果文件不存在，无法分享。');
    }
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(filePath)],
        text: text,
      ),
    );
  }
}
