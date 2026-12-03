/// 本地「基础调整 + 人像美颜」参数。
///
/// 全部在设备本地处理，不联网、不上传。参数范围统一为 -100..100（调整类）
/// 或 0..100（增强类），与主流修图 App 的滑块习惯一致。
///
/// 设计参考（开源项目，思路借鉴，代码为原创实现）：
/// - pixpark/gpupixel `BeautyFaceUnitFilter`：肤色概率 p + 方差引导磨皮 + 高通锐化 + 美白 LUT
/// - AkatsukiRika/OpenPS：Beautify(Smooth/White/Blusher) 与 Adjust(Contrast/Exposure/Saturation/Sharpen/Brightness) 分组
/// - burhanrashid52/PhotoEditor、mukeshsolanki/photofilter：亮度/对比度/饱和度/锐化/暗角等基础滤镜清单
class AdjustParams {
  const AdjustParams({
    this.brightness = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.exposure = 0,
    this.warmth = 0,
    this.sharpen = 0,
    this.vignette = 0,
    this.smooth = 0,
    this.whiten = 0,
    this.blush = 0,
  });

  /// 亮度 -100..100
  final double brightness;

  /// 对比度 -100..100
  final double contrast;

  /// 饱和度 -100..100
  final double saturation;

  /// 曝光 -100..100
  final double exposure;

  /// 色温 -100（偏冷）..100（偏暖）
  final double warmth;

  /// 锐化 0..100
  final double sharpen;

  /// 暗角 0..100
  final double vignette;

  /// 磨皮 0..100（仅作用于肤色区域）
  final double smooth;

  /// 美白 0..100（仅作用于肤色区域）
  final double whiten;

  /// 红润 0..100（仅作用于肤色区域）
  final double blush;

  static const AdjustParams identity = AdjustParams();

  bool get hasAdjustments =>
      brightness != 0 ||
      contrast != 0 ||
      saturation != 0 ||
      exposure != 0 ||
      warmth != 0 ||
      sharpen != 0 ||
      vignette != 0;

  bool get hasBeauty => smooth != 0 || whiten != 0 || blush != 0;

  bool get isIdentity => !hasAdjustments && !hasBeauty;

  AdjustParams copyWith({
    double? brightness,
    double? contrast,
    double? saturation,
    double? exposure,
    double? warmth,
    double? sharpen,
    double? vignette,
    double? smooth,
    double? whiten,
    double? blush,
  }) {
    return AdjustParams(
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
      exposure: exposure ?? this.exposure,
      warmth: warmth ?? this.warmth,
      sharpen: sharpen ?? this.sharpen,
      vignette: vignette ?? this.vignette,
      smooth: smooth ?? this.smooth,
      whiten: whiten ?? this.whiten,
      blush: blush ?? this.blush,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'brightness': brightness,
        'contrast': contrast,
        'saturation': saturation,
        'exposure': exposure,
        'warmth': warmth,
        'sharpen': sharpen,
        'vignette': vignette,
        'smooth': smooth,
        'whiten': whiten,
        'blush': blush,
      };

  static double _d(Object? v) => (v is num) ? v.toDouble() : 0.0;

  factory AdjustParams.fromMap(Map<String, Object?> m) {
    return AdjustParams(
      brightness: _d(m['brightness']),
      contrast: _d(m['contrast']),
      saturation: _d(m['saturation']),
      exposure: _d(m['exposure']),
      warmth: _d(m['warmth']),
      sharpen: _d(m['sharpen']),
      vignette: _d(m['vignette']),
      smooth: _d(m['smooth']),
      whiten: _d(m['whiten']),
      blush: _d(m['blush']),
    );
  }

  /// 可读的效果摘要，写入结果页「提示词/信息」处。
  String get summaryLabel {
    final List<String> parts = <String>[];
    void add(String name, double v) {
      if (v != 0) parts.add('$name${v > 0 ? '+' : ''}${v.round()}');
    }

    add('亮度', brightness);
    add('对比', contrast);
    add('饱和', saturation);
    add('曝光', exposure);
    add('色温', warmth);
    add('锐化', sharpen);
    add('暗角', vignette);
    add('磨皮', smooth);
    add('美白', whiten);
    add('红润', blush);
    if (parts.isEmpty) return '原图（未调整）';
    return '本地调整：${parts.join(' ')}';
  }
}
