import 'dart:io';
import 'dart:typed_data';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/media/image_import_service.dart';
import '../../core/models/adjust_params.dart';
import '../../core/services/local_enhance_service.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ls_card.dart';
import '../../core/widgets/primary_button.dart';

/// 本地「基础调整 · 人像美颜」页。离线逐像素处理，不联网、不上传。
class AdjustPage extends StatefulWidget {
  const AdjustPage({super.key, this.initialParams = AdjustParams.identity});

  /// 可选初始参数（测试/预设使用；常规入口为 identity）。
  final AdjustParams initialParams;

  @override
  State<AdjustPage> createState() => _AdjustPageState();
}

enum _Tab { adjust, beauty }

class _AdjustPageState extends State<AdjustPage> {
  static const LocalEnhanceService _service = LocalEnhanceService();

  bool _initialized = false;
  ImportedImage? _image;
  Uint8List? _originalPreview; // 缩放后的原图（对比用）
  Uint8List? _preview; // 当前参数处理后的预览
  AdjustParams _p = AdjustParams.identity;
  _Tab _tab = _Tab.adjust;
  bool _loadingBase = true;
  bool _previewing = false;
  bool _applying = false;
  bool _holdingOriginal = false;
  String? _error;
  int _previewToken = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _p = widget.initialParams;
    _tab = _p.hasBeauty ? _Tab.beauty : _Tab.adjust;
    _load();
  }

  Future<void> _load() async {
    final AppServices s = AppScope.of(context);
    final ImportedImage? image = s.draft.image;
    if (image == null) {
      setState(() => _loadingBase = false);
      return;
    }
    setState(() {
      _image = image;
      _loadingBase = true;
      _error = null;
    });
    try {
      final Uint8List bytes = await File(image.path).readAsBytes();
      final Uint8List base = await _service.render(bytes, AdjustParams.identity, maxEdge: 900);
      Uint8List preview = base;
      if (!_p.isIdentity) {
        preview = await _service.render(base, _p);
      }
      if (!mounted) return;
      setState(() {
        _originalPreview = base;
        _preview = preview;
        _loadingBase = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingBase = false;
        _error = '无法读取图片：$e';
      });
    }
  }

  Future<void> _recomputePreview() async {
    final Uint8List? base = _originalPreview;
    if (base == null) return;
    final int token = ++_previewToken;
    setState(() => _previewing = true);
    try {
      final Uint8List out = await _service.render(base, _p);
      if (!mounted || token != _previewToken) return;
      setState(() {
        _preview = out;
        _previewing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _previewing = false);
    }
  }

  void _setParams(AdjustParams p) {
    setState(() => _p = p);
    _recomputePreview();
  }

  Future<void> _apply() async {
    final ImportedImage? image = _image;
    if (image == null) return;
    final AppServices s = AppScope.of(context);
    setState(() => _applying = true);
    try {
      final job = await _service.applyAndSave(
        sourcePath: image.path,
        params: _p,
        history: s.historyRepo,
        parentJobId: s.draft.parentJobId,
      );
      if (!mounted) return;
      context.pushReplacement('/result/${job.jobId}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _applying = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('处理失败：$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('基础调整 · 美颜'),
        actions: <Widget>[
          IconButton(
            tooltip: '重置',
            onPressed: _p.isIdentity ? null : () => _setParams(AdjustParams.identity),
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
      body: _image == null
          ? EmptyState(
              icon: Icons.photo_outlined,
              title: '还没有选择照片',
              actionLabel: '去选图',
              onAction: () => context.push('/pick'),
            )
          : Column(
              children: <Widget>[
                _previewArea(),
                _tabBar(),
                Expanded(child: _controls()),
                _bottomBar(),
              ],
            ),
    );
  }

  Widget _previewArea() {
    final ImportedImage? image = _image;
    final double aspect = (image != null && image.width > 0 && image.height > 0)
        ? image.width / image.height
        : 4 / 5;
    final Uint8List? shown = _holdingOriginal ? _originalPreview : _preview;
    return Container(
      width: double.infinity,
      color: Colors.black,
      constraints: const BoxConstraints(maxHeight: 360),
      child: AspectRatio(
        aspectRatio: aspect.clamp(0.6, 1.8).toDouble(),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (_loadingBase)
              const Center(child: CircularProgressIndicator())
            else if (_error != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(_error!, style: TextStyle(color: AppColors.error)),
                ),
              )
            else if (shown != null)
              Image.memory(shown, fit: BoxFit.contain, gaplessPlayback: true),
            Positioned(
              left: 12,
              top: 12,
              child: _holdBadge(),
            ),
            if (_previewing)
              const Positioned(
                right: 12,
                top: 12,
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _holdBadge() {
    return GestureDetector(
      onTapDown: (_) => setState(() => _holdingOriginal = true),
      onTapUp: (_) => setState(() => _holdingOriginal = false),
      onTapCancel: () => setState(() => _holdingOriginal = false),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const <Widget>[
            Icon(Icons.compare_rounded, size: 14, color: Colors.white),
            SizedBox(width: 4),
            Text('按住看原图', style: TextStyle(color: Colors.white, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget _tabBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.screenH, AppSpacing.x2, AppSpacing.screenH, 0),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: <Widget>[
          _tabItem('调整', _Tab.adjust),
          _tabItem('美颜', _Tab.beauty),
        ],
      ),
    );
  }

  Widget _tabItem(String label, _Tab tab) {
    final bool active = _tab == tab;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = tab),
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AppColors.surfaceElevated : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: AppTypography.body.copyWith(
              color: active ? AppColors.textPrimary : AppColors.textTertiary,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls() {
    if (_tab == _Tab.adjust) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, AppSpacing.x3, AppSpacing.screenH, AppSpacing.x3),
        children: <Widget>[
          _signedSlider('亮度', _p.brightness, (v) => _p = _p.copyWith(brightness: v)),
          _signedSlider('对比度', _p.contrast, (v) => _p = _p.copyWith(contrast: v)),
          _signedSlider('饱和度', _p.saturation, (v) => _p = _p.copyWith(saturation: v)),
          _signedSlider('曝光', _p.exposure, (v) => _p = _p.copyWith(exposure: v)),
          _signedSlider('色温', _p.warmth, (v) => _p = _p.copyWith(warmth: v)),
          _unitSlider('锐化', _p.sharpen, (v) => _p = _p.copyWith(sharpen: v)),
          _unitSlider('暗角', _p.vignette, (v) => _p = _p.copyWith(vignette: v)),
          const SizedBox(height: AppSpacing.x3),
          _hint('色温右暖左冷；锐化会提升细节，注意别过度产生噪点。'),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, AppSpacing.x3, AppSpacing.screenH, AppSpacing.x3),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _setParams(
                  _p.copyWith(smooth: 45, whiten: 35, blush: 15),
                ),
                icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                label: const Text('一键美颜'),
              ),
            ),
            const SizedBox(width: AppSpacing.x2),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _setParams(
                  _p.copyWith(smooth: 22, whiten: 22, blush: 0),
                ),
                icon: const Icon(Icons.water_drop_outlined, size: 18),
                label: const Text('清透自然'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.x3),
        _unitSlider('磨皮', _p.smooth, (v) => _p = _p.copyWith(smooth: v)),
        _unitSlider('美白', _p.whiten, (v) => _p = _p.copyWith(whiten: v)),
        _unitSlider('红润', _p.blush, (v) => _p = _p.copyWith(blush: v)),
        const SizedBox(height: AppSpacing.x3),
        _hint('美颜仅作用于肤色区域：磨皮按局部方差自适应，保留五官与发丝细节；红润为肤色区域自然提气色（非定点彩妆）。'),
      ],
    );
  }

  Widget _signedSlider(String label, double value, ValueChanged<double> onChanged) {
    return _slider(
      label: label,
      value: value,
      min: -100,
      max: 100,
      display: value.round().toString(),
      onChanged: onChanged,
      centerZero: true,
    );
  }

  Widget _unitSlider(String label, double value, ValueChanged<double> onChanged) {
    return _slider(
      label: label,
      value: value,
      min: 0,
      max: 100,
      display: value.round().toString(),
      onChanged: onChanged,
    );
  }

  Widget _slider({
    required String label,
    required double value,
    required double min,
    required double max,
    required String display,
    required ValueChanged<double> onChanged,
    bool centerZero = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(label, style: AppTypography.body),
              const Spacer(),
              Text(display, style: AppTypography.caption.copyWith(color: AppColors.primary)),
            ],
          ),
          Slider(
            value: value.clamp(min, max).toDouble(),
            min: min,
            max: max,
            divisions: (max - min).round(),
            activeColor: AppColors.primary,
            onChanged: (v) {
              setState(() => onChanged(v));
            },
            onChangeEnd: (_) => _recomputePreview(),
          ),
        ],
      ),
    );
  }

  Widget _hint(String text) {
    return LsCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 16, color: AppColors.textTertiary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: AppTypography.caption.copyWith(color: AppColors.textSecondary)),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH, AppSpacing.x2, AppSpacing.screenH, AppSpacing.x3),
        decoration: BoxDecoration(
          color: AppColors.background,
          border: Border(top: BorderSide(color: AppColors.divider, width: 0.6)),
        ),
        child: Row(
          children: <Widget>[
            SecondaryButton(
              label: '重置',
              icon: Icons.restart_alt_rounded,
              onPressed: _p.isIdentity ? null : () => _setParams(AdjustParams.identity),
            ),
            const SizedBox(width: AppSpacing.x3),
            Expanded(
              child: PrimaryButton(
                label: '应用并保存',
                icon: Icons.check_rounded,
                loading: _applying,
                onPressed: (_p.isIdentity || _loadingBase || _applying) ? null : _apply,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
