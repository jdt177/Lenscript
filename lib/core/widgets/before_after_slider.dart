import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';

/// 中轴拖动式 Before–After 对比。左=before（原图），右=after（效果）。
class BeforeAfterSlider extends StatefulWidget {
  const BeforeAfterSlider({
    super.key,
    required this.before,
    required this.after,
    this.beforeLabel = '原图',
    this.afterLabel = 'AI 修图后',
    this.height,
  });

  final Widget before;
  final Widget after;
  final String beforeLabel;
  final String afterLabel;
  final double? height;

  @override
  State<BeforeAfterSlider> createState() => _BeforeAfterSliderState();
}

class _BeforeAfterSliderState extends State<BeforeAfterSlider> {
  double _pos = 0.5;

  void _update(double localX, double width) {
    setState(() {
      _pos = (localX / width).clamp(0.02, 0.98);
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final double height = widget.height ?? constraints.maxHeight;
        return GestureDetector(
          onTapDown: (d) => _update(d.localPosition.dx, width),
          onHorizontalDragUpdate: (d) => _update(d.localPosition.dx, width),
          child: SizedBox(
            width: width,
            height: height,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  widget.after,
                  ClipRect(
                    clipper: _LeftClipper(_pos),
                    child: widget.before,
                  ),
                  // 中轴线
                  Positioned(
                    left: width * _pos - 1,
                    top: 0,
                    bottom: 0,
                    child: Container(width: 2, color: Colors.white.withValues(alpha: 0.9)),
                  ),
                  // 把手
                  Positioned(
                    left: width * _pos - 18,
                    top: height / 2 - 18,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: <BoxShadow>[
                          BoxShadow(color: AppColors.scrim, blurRadius: 8),
                        ],
                      ),
                      child: Icon(Icons.drag_indicator, size: 20, color: AppColors.primaryOn),
                    ),
                  ),
                  _label(widget.beforeLabel, left: 12),
                  _label(widget.afterLabel, right: 12),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _label(String text, {double? left, double? right}) {
    return Positioned(
      left: left,
      right: right,
      bottom: 12,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.scrim,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          text,
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _LeftClipper extends CustomClipper<Rect> {
  _LeftClipper(this.fraction);
  final double fraction;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * fraction, size.height);

  @override
  bool shouldReclip(_LeftClipper oldClipper) => oldClipper.fraction != fraction;
}
