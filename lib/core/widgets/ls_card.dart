import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';

/// 暗色卡片：一级卡片 #1A1A1D，可选浮层 #242428，柔和描边。
class LsCard extends StatelessWidget {
  const LsCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.x4),
    this.elevated = false,
    this.onTap,
    this.borderRadius,
    this.color,
    this.border = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool elevated;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;
  final Color? color;
  final bool border;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = borderRadius ?? AppRadius.allLarge;
    final Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? (elevated ? AppColors.surfaceElevated : AppColors.surface),
        borderRadius: radius,
        border: border ? Border.all(color: AppColors.cardBorder) : null,
      ),
      child: child,
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: content,
      ),
    );
  }
}
