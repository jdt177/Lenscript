import 'package:flutter/foundation.dart';

import '../core/media/image_import_service.dart';
import '../core/models/skill.dart';

/// 跨页草稿：进入技能库再返回、编辑提示词、从结果页再编辑都保留原图/Skill/提示词。
class DraftController extends ChangeNotifier {
  List<ImportedImage> _images = <ImportedImage>[];
  Skill? _skill;
  String _prompt = '';
  String? _parentJobId;

  /// 结果页「重新编辑」时使用的原始输入图（不是 AI 生成结果）。
  ImportedImage? _seedFromResult;

  /// 主图（第一张）；多数单图技能只需要它。
  ImportedImage? get image => _images.isEmpty ? null : _images.first;
  List<ImportedImage> get images => List<ImportedImage>.unmodifiable(_images);
  int get imageCount => _images.length;
  Skill? get skill => _skill;
  String get prompt => _prompt;
  String? get parentJobId => _parentJobId;
  ImportedImage? get seededResults => _seedFromResult;

  bool get hasImage => _images.isNotEmpty;

  void setImage(ImportedImage image, {bool keepPrompt = false}) {
    setImages(<ImportedImage>[image], keepPrompt: keepPrompt);
  }

  void setImages(List<ImportedImage> images, {bool keepPrompt = false}) {
    _images = List<ImportedImage>.of(images);
    _seedFromResult = null;
    if (!keepPrompt) {
      _prompt = '';
      _skill = null;
      _parentJobId = null;
    }
    notifyListeners();
  }

  void addImages(List<ImportedImage> images) {
    if (images.isEmpty) return;
    _images = <ImportedImage>[..._images, ...images];
    notifyListeners();
  }

  void applySkill(Skill skill) {
    _skill = skill;
    // 模板展开到提示词区，用户可继续修改；不锁定。
    _prompt = skill.resolvePrompt(userPrompt: '');
    notifyListeners();
  }

  void setPrompt(String value) {
    _prompt = value;
    notifyListeners();
  }

  void clear() {
    _images = <ImportedImage>[];
    _skill = null;
    _prompt = '';
    _parentJobId = null;
    _seedFromResult = null;
    notifyListeners();
  }

  /// 从结果页继续编辑：以本次任务的原始输入图为起点，继承提示词与 Skill。
  void seedFromResult({
    required ImportedImage result,
    required String prompt,
    Skill? skill,
    String? parentJobId,
  }) {
    seedFromImages(
      images: <ImportedImage>[result],
      prompt: prompt,
      skill: skill,
      parentJobId: parentJobId,
    );
  }

  /// 多图技能重新编辑：恢复最初的所有原图。
  void seedFromImages({
    required List<ImportedImage> images,
    required String prompt,
    Skill? skill,
    String? parentJobId,
  }) {
    _images = List<ImportedImage>.of(images);
    _seedFromResult = images.isEmpty ? null : images.first;
    _prompt = prompt;
    _skill = skill;
    _parentJobId = parentJobId;
    notifyListeners();
  }
}
