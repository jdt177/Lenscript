import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:sqflite/sqflite.dart';

import '../models/skill.dart';
import 'app_database.dart';
import 'settings_repository.dart';

/// Skill 仓库：内置只读 JSON（assets/skills）+ 用户自定义（SQLite）+ 收藏（偏好存储）。
class SkillRepository {
  SkillRepository({required SettingsRepository settings, AppDatabase? db})
      : _settings = settings,
        _db = db ?? AppDatabase.instance;

  final SettingsRepository _settings;
  final AppDatabase _db;

  /// 随 App 离线发布的内置原创模板清单。
  /// 顺序即 App 内默认展示顺序：基础常用 → 人像/创意精选 → 风景精选 → 其余全部，热点/常用在前。
  static const List<String> bundledAssets = <String>[
    // 基础常用
    'assets/skills/quality_enhance.json',
    'assets/skills/portrait_natural.json',
    'assets/skills/film_color.json',
    'assets/skills/landscape_layers.json',
    'assets/skills/night_denoise.json',
    'assets/skills/warm_mood.json',
    // 人像 / 创意精选（热门）
    'assets/skills/v2x_travel_sticker_card.json',
    'assets/skills/v2x_handdrawn_continuation.json',
    'assets/skills/v2x_midcentury_poster.json',
    'assets/skills/v2x_gathered_scenes_zine.json',
    'assets/skills/v2x_minimal_zine_poster.json',
    'assets/skills/v2x_citysea_editorial.json',
    'assets/skills/v2x_oil_palette_temple.json',
    'assets/skills/v2x_handdrawn_letters_split.json',
    'assets/skills/v2_natural_retouch.json',
    'assets/skills/v2_japanese_fresh.json',
    'assets/skills/v2_korean_idphoto.json',
    'assets/skills/v2_kodak_portra.json',
    'assets/skills/v2_retro_80s.json',
    'assets/skills/v2_hongkong_90s.json',
    'assets/skills/v2_xhs_doodle.json',
    'assets/skills/v2_ghibli.json',
    'assets/skills/v2_triptych.json',
    'assets/skills/v2_old_photo_restore.json',
    'assets/skills/v2_product_photo.json',
    'assets/skills/v2_food_shot.json',
    // 风景 / 旅行精选（热门）
    'assets/skills/v2land_l07.json',
    'assets/skills/v2land_l09.json',
    'assets/skills/v2land_l13.json',
    'assets/skills/v2land_l23.json',
    'assets/skills/v2land_l21.json',
    'assets/skills/v2land_l29.json',
    'assets/skills/v2land_l30.json',
    'assets/skills/v2land_l01.json',
    'assets/skills/v2land_l04.json',
    'assets/skills/v2land_l11.json',
    'assets/skills/v2land_l16.json',
    'assets/skills/v2land_l20.json',
    // 其余人像 / 创意（提示词库 v2 全部 50 条）
    'assets/skills/v2all_p02.json',
    'assets/skills/v2all_p03.json',
    'assets/skills/v2all_p04.json',
    'assets/skills/v2all_p05.json',
    'assets/skills/v2all_p06.json',
    'assets/skills/v2all_p07.json',
    'assets/skills/v2all_p08.json',
    'assets/skills/v2all_p10.json',
    'assets/skills/v2all_p11.json',
    'assets/skills/v2all_p13.json',
    'assets/skills/v2all_p14.json',
    'assets/skills/v2all_p15.json',
    'assets/skills/v2all_p19.json',
    'assets/skills/v2all_p20.json',
    'assets/skills/v2all_p21.json',
    'assets/skills/v2all_p22.json',
    'assets/skills/v2all_p24.json',
    'assets/skills/v2all_p25.json',
    'assets/skills/v2all_p27.json',
    'assets/skills/v2all_p28.json',
    'assets/skills/v2all_p29.json',
    'assets/skills/v2all_p30.json',
    'assets/skills/v2all_p31.json',
    'assets/skills/v2all_p32.json',
    'assets/skills/v2all_p34.json',
    'assets/skills/v2all_p35.json',
    'assets/skills/v2all_p36.json',
    'assets/skills/v2all_p37.json',
    'assets/skills/v2all_p38.json',
    'assets/skills/v2all_p39.json',
    'assets/skills/v2all_p40.json',
    'assets/skills/v2all_p42.json',
    'assets/skills/v2all_p43.json',
    'assets/skills/v2all_p44.json',
    'assets/skills/v2all_p45.json',
    'assets/skills/v2all_p46.json',
    'assets/skills/v2all_p48.json',
    'assets/skills/v2all_p49.json',
    // 其余风景（风景旅行全部 30 条）
    'assets/skills/v2land_l02.json',
    'assets/skills/v2land_l03.json',
    'assets/skills/v2land_l05.json',
    'assets/skills/v2land_l06.json',
    'assets/skills/v2land_l08.json',
    'assets/skills/v2land_l10.json',
    'assets/skills/v2land_l12.json',
    'assets/skills/v2land_l14.json',
    'assets/skills/v2land_l15.json',
    'assets/skills/v2land_l17.json',
    'assets/skills/v2land_l18.json',
    'assets/skills/v2land_l19.json',
    'assets/skills/v2land_l22.json',
    'assets/skills/v2land_l24.json',
    'assets/skills/v2land_l25.json',
    'assets/skills/v2land_l26.json',
    'assets/skills/v2land_l27.json',
    'assets/skills/v2land_l28.json',
  ];

  List<Skill>? _bundledCache;

  Future<List<Skill>> _loadBundled() async {
    if (_bundledCache != null) return _bundledCache!;
    final List<Skill> result = <Skill>[];
    for (final String asset in bundledAssets) {
      try {
        final String raw = await rootBundle.loadString(asset);
        result.add(Skill.fromJson(jsonDecode(raw) as Map<String, Object?>));
      } catch (_) {
        // 单个资源解析失败不影响其余技能加载。
      }
    }
    _bundledCache = result;
    return result;
  }

  Future<List<Skill>> _loadCustom() async {
    final Database db = await _db.database;
    final List<Map<String, Object?>> rows = await db.query('custom_skills');
    return rows.map((r) {
      final Skill s = Skill.fromJson(jsonDecode(r['payload'] as String) as Map<String, Object?>);
      return s.copyWith(isCustom: true);
    }).toList();
  }

  Future<List<Skill>> loadSkills() async {
    final List<Skill> bundled = await _loadBundled();
    final List<Skill> custom = await _loadCustom();
    return <Skill>[...bundled, ...custom];
  }

  Future<Skill?> byId(String id) async {
    final List<Skill> all = await loadSkills();
    for (final Skill s in all) {
      if (s.id == id) return s;
    }
    return null;
  }

  Future<void> upsertCustom(Skill skill) async {
    final Database db = await _db.database;
    await db.insert(
      'custom_skills',
      <String, Object?>{
        'id': skill.id,
        'updatedAt': DateTime.now().toIso8601String(),
        'payload': jsonEncode(skill.copyWith(isCustom: true).toJson()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteCustom(String id) async {
    final Database db = await _db.database;
    await db.delete('custom_skills', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  Future<Set<String>> loadFavorites() => _settings.loadFavorites();

  Future<void> toggleFavorite(String id, bool value) async {
    final Set<String> favs = await _settings.loadFavorites();
    if (value) {
      favs.add(id);
    } else {
      favs.remove(id);
    }
    await _settings.saveFavorites(favs);
  }
}
