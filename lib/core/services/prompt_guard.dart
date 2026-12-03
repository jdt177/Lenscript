/// 统一生成提示词的画幅要求和基本约束。
class PromptGuard {
  const PromptGuard._();

  static const String marker = '【画面与一致性约束】';
  static const String canvasOption = 'canvasAspectRatio';
  static const String autoCanvas = 'auto';

  static final RegExp _ratio = RegExp(r'^(\d{1,3})\s*[:：]\s*(\d{1,3})$');
  static final RegExp _explicitRatio = RegExp(
    r'^\s*(?:【(?:输出画幅|画幅|宽高比)】|(?:输出)?(?:画幅|宽高比)\s*[:：]?)\s*(\d{1,3}\s*[:：]\s*\d{1,3})(?!\d)',
    multiLine: true,
  );

  static ({int width, int height})? parseRatio(String? value) {
    final RegExpMatch? match = _ratio.firstMatch(value?.trim() ?? '');
    if (match == null) return null;
    final int width = int.parse(match[1]!);
    final int height = int.parse(match[2]!);
    return width > 0 && height > 0 ? (width: width, height: height) : null;
  }

  static String? selectCanvas(String prompt, String? skillCanvas) {
    final String? value = _explicitRatio.firstMatch(prompt)?[1];
    final ratio = parseRatio(value);
    if (ratio != null) return '${ratio.width}:${ratio.height}';
    return skillCanvas;
  }

  static String harden(String prompt, {String? canvasAspectRatio}) {
    if (prompt.contains(marker)) return prompt;
    final String? canvas = selectCanvas(prompt, canvasAspectRatio);
    final ratio = parseRatio(canvas);
    final String ratioClause = switch (canvas) {
      autoCanvas => '按提示要求完成版式，保持主体比例；各分区按版式指定的比例和顺序布置。',
      _ when ratio != null => '输出画布宽高比为 ${ratio.width}:${ratio.height}，按提示保留各区布局和比例；禁止拉伸或扭曲主体。',
      _ => '保持原图的宽高比、横竖方向及构图。除提示明确要求的局部调整外，保留画面边缘及主体位置，禁止裁剪、拉伸、扩画和添加边框。',
    };
    return '$prompt\n\n$marker\n'
        '- $ratioClause\n'
        '- 保留未要求改动的主体身份、五官、姿态和关键物体；风格、服装和材质按明确要求修改。\n'
        '- 保持光源、阴影与材质相互一致，避免过度磨皮、塑料感和锐化光晕。\n'
        '- 手部与五官结构自然，避免多余手指、错位肢体和意外重复。\n'
        '- 只输出一张成图。版式需要分区时，将分区排在同一成图中。\n'
        '- 新增文字和水印须有提示依据。不得臆造日期、年份和编号，用户指定的文字须逐字保留。';
  }
}
