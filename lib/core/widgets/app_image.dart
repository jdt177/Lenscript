import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';

/// 同时支持 assets 资源路径与本地文件路径的图片组件，带柔和占位与错误态。
class AppImage extends StatelessWidget {
  const AppImage(
    this.source, {
    super.key,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
  });

  final String? source;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    Widget child;
    final String? src = source;
    if (src == null || src.isEmpty) {
      child = _placeholder();
    } else if (src.startsWith('assets/')) {
      child = Image.asset(
        src,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    } else {
      child = Image.file(
        File(src),
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    }
    if (borderRadius != null) {
      child = ClipRRect(borderRadius: borderRadius!, child: child);
    }
    return child;
  }

  Widget _placeholder() {
    return Container(
      width: width,
      height: height,
      color: AppColors.surfaceElevated,
      alignment: Alignment.center,
      child: Icon(Icons.image_outlined, color: AppColors.textTertiary, size: 28),
    );
  }
}
