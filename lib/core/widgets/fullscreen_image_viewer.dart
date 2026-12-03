import 'dart:io';

import 'package:material_ui/material_ui.dart';

/// 全屏看图：支持双指缩放 / 拖动，双击在 1x 与 2.5x 之间切换。
class FullscreenImageViewer extends StatefulWidget {
  const FullscreenImageViewer({
    super.key,
    required this.path,
    this.title = '查看大图',
  });

  final String path;
  final String title;

  @override
  State<FullscreenImageViewer> createState() => _FullscreenImageViewerState();
}

class _FullscreenImageViewerState extends State<FullscreenImageViewer> {
  final TransformationController _controller = TransformationController();
  TapDownDetails? _doubleTapDetails;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _zoomed => _controller.value != Matrix4.identity();

  void _handleDoubleTap() {
    if (_zoomed) {
      _controller.value = Matrix4.identity();
      return;
    }
    final Offset pos = _doubleTapDetails?.localPosition ?? Offset.zero;
    const double scale = 2.5;
    final Matrix4 m = Matrix4.identity()
      ..translate(-pos.dx * (scale - 1), -pos.dy * (scale - 1))
      ..scale(scale);
    _controller.value = m;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.6),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(widget.title),
        actions: <Widget>[
          IconButton(
            tooltip: '重置缩放',
            onPressed: () => _controller.value = Matrix4.identity(),
            icon: const Icon(Icons.center_focus_strong_outlined),
          ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: GestureDetector(
        onDoubleTapDown: (TapDownDetails d) => _doubleTapDetails = d,
        onDoubleTap: _handleDoubleTap,
        child: InteractiveViewer(
          transformationController: _controller,
          minScale: 1,
          maxScale: 5,
          clipBehavior: Clip.none,
          child: SizedBox.expand(
            child: Image.file(
              File(widget.path),
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Center(
                child: Icon(Icons.image_not_supported_outlined,
                    color: Colors.white54, size: 48),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
