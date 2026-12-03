/// Skill 是声明式数据（JSON），不具备任何脚本执行能力。
class SkillVariable {
  const SkillVariable({
    required this.key,
    this.label = '',
    this.type = 'text',
    this.defaultValue = '',
    this.required = false,
  });

  final String key;
  final String label;
  final String type;
  final String defaultValue;
  final bool required;

  Map<String, Object?> toJson() => <String, Object?>{
        'key': key,
        'label': label,
        'type': type,
        'default': defaultValue,
        'required': required,
      };

  static SkillVariable fromJson(Map<String, Object?> j) => SkillVariable(
        key: (j['key'] as String?) ?? '',
        label: (j['label'] as String?) ?? '',
        type: (j['type'] as String?) ?? 'text',
        defaultValue: (j['default'] as String?) ?? '',
        required: (j['required'] as bool?) ?? false,
      );
}

class SkillSource {
  const SkillSource({
    this.type = 'original',
    this.author = 'Lenscript',
    this.url,
    this.license = '原创',
  });

  final String type;
  final String author;
  final String? url;
  final String license;

  String get label {
    final String by = author.isEmpty ? 'Lenscript' : author;
    return '$by · $license';
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'type': type,
        'author': author,
        'url': url,
        'license': license,
      };

  static SkillSource fromJson(Map<String, Object?>? j) {
    if (j == null) return const SkillSource();
    return SkillSource(
      type: (j['type'] as String?) ?? 'original',
      author: (j['author'] as String?) ?? 'Lenscript',
      url: j['url'] as String?,
      license: (j['license'] as String?) ?? '原创',
    );
  }
}

class Skill {
  const Skill({
    required this.id,
    required this.version,
    required this.title,
    required this.category,
    required this.summary,
    this.description = '',
    this.source = const SkillSource(),
    required this.promptTemplate,
    this.negativePrompt,
    this.canvasAspectRatio,
    this.variables = const <SkillVariable>[],
    this.requires = const <String>['image_input', 'image_output', 'image_edit'],
    this.tags = const <String>[],
    this.minImages = 1,
    this.maxImages = 1,
    this.coverAsset,
    this.enabled = true,
    this.isCustom = false,
  });

  final String id;
  final String version;
  final String title;
  final String category;
  final String summary;
  final String description;
  final SkillSource source;
  final String promptTemplate;
  final String? negativePrompt;

  /// 输出画布的宽高比（如 3:4）。auto 表示由版式决定，空值保持原图画幅。
  final String? canvasAspectRatio;
  final List<SkillVariable> variables;
  final List<String> requires;
  final List<String> tags;

  /// 生成该技能需要上传的照片数量范围。默认单图技能为 1–1。
  final int minImages;
  final int maxImages;

  bool get isMultiImage => minImages > 1;

  bool get supportsMultipleImages => maxImages > 1;

  /// 例如「1 张」「2–9 张」。
  String get imageCountLabel =>
      maxImages > minImages ? '$minImages–$maxImages 张' : '$minImages 张';

  /// 封面资源路径（assets 内置或本地文件路径）。
  final String? coverAsset;

  final bool enabled;
  final bool isCustom;

  /// 展开模板变量，生成最终可读提示词。
  String resolvePrompt({String userPrompt = '', Map<String, String> extra = const {}}) {
    var result = promptTemplate;
    final Map<String, String> values = <String, String>{
      'user_prompt': userPrompt,
      ...extra,
    };
    for (final SkillVariable v in variables) {
      values.putIfAbsent(v.key, () => v.defaultValue);
    }
    values.forEach((key, value) {
      result = result.replaceAll('{{$key}}', value.trim());
    });
    // 清理未使用的占位符，避免用户看到生硬的 {{...}}。
    result = result.replaceAll(RegExp(r'\s*\{\{[a-zA-Z0-9_]+\}\}\s*'), '');
    result = result.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    return result;
  }

  Skill copyWith({
    String? id,
    String? version,
    String? title,
    String? category,
    String? summary,
    String? description,
    SkillSource? source,
    String? promptTemplate,
    String? negativePrompt,
    String? canvasAspectRatio,
    List<SkillVariable>? variables,
    List<String>? requires,
    List<String>? tags,
    int? minImages,
    int? maxImages,
    String? coverAsset,
    bool? enabled,
    bool? isCustom,
  }) {
    return Skill(
      id: id ?? this.id,
      version: version ?? this.version,
      title: title ?? this.title,
      category: category ?? this.category,
      summary: summary ?? this.summary,
      description: description ?? this.description,
      source: source ?? this.source,
      promptTemplate: promptTemplate ?? this.promptTemplate,
      negativePrompt: negativePrompt ?? this.negativePrompt,
      canvasAspectRatio: canvasAspectRatio ?? this.canvasAspectRatio,
      variables: variables ?? this.variables,
      requires: requires ?? this.requires,
      tags: tags ?? this.tags,
      minImages: minImages ?? this.minImages,
      maxImages: maxImages ?? this.maxImages,
      coverAsset: coverAsset ?? this.coverAsset,
      enabled: enabled ?? this.enabled,
      isCustom: isCustom ?? this.isCustom,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'version': version,
        'title': title,
        'category': category,
        'summary': summary,
        'description': description,
        'source': source.toJson(),
        'promptTemplate': promptTemplate,
        'negativePrompt': negativePrompt,
        if (canvasAspectRatio != null) 'canvasAspectRatio': canvasAspectRatio,
        'variables': variables.map((v) => v.toJson()).toList(),
        'requires': requires,
        'tags': tags,
        'minImages': minImages,
        'maxImages': maxImages,
        'coverAsset': coverAsset,
        'enabled': enabled,
        'isCustom': isCustom,
      };

  static Skill fromJson(Map<String, Object?> j) {
    return Skill(
      id: (j['id'] as String?) ?? 'skill.unknown',
      version: (j['version'] as String?) ?? '1.0.0',
      title: (j['title'] as String?) ?? '未命名技能',
      category: (j['category'] as String?) ?? '创意',
      summary: (j['summary'] as String?) ?? '',
      description: (j['description'] as String?) ?? '',
      source: SkillSource.fromJson((j['source'] as Map?)?.cast<String, Object?>()),
      promptTemplate: (j['promptTemplate'] as String?) ?? '',
      negativePrompt: j['negativePrompt'] as String?,
      canvasAspectRatio: j['canvasAspectRatio'] as String?,
      variables: ((j['variables'] as List<Object?>?) ?? const <Object?>[])
          .map((e) => SkillVariable.fromJson((e as Map).cast<String, Object?>()))
          .toList(),
      requires: ((j['requires'] as List<Object?>?) ?? const <Object?>[])
          .map((e) => e.toString())
          .toList(),
      tags: ((j['tags'] as List<Object?>?) ?? const <Object?>[]).map((e) => e.toString()).toList(),
      minImages: ((j['minImages'] as int?) ?? 1).clamp(1, 9),
      maxImages: ((j['maxImages'] as int?) ??
              (j['minImages'] as int?) ??
              1)
          .clamp(1, 9),
      coverAsset: j['coverAsset'] as String?,
      enabled: (j['enabled'] as bool?) ?? true,
      isCustom: (j['isCustom'] as bool?) ?? false,
    );
  }
}
