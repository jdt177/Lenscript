import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/generation_job.dart';
import 'app_database.dart';

class HistoryRepository {
  HistoryRepository({AppDatabase? db}) : _db = db ?? AppDatabase.instance;

  final AppDatabase _db;

  Future<void> upsert(GenerationJob job) async {
    final Database db = await _db.database;
    await db.insert(
      'generation_jobs',
      <String, Object?>{
        'jobId': job.jobId,
        'createdAt': job.createdAt.toIso8601String(),
        'updatedAt': job.updatedAt.toIso8601String(),
        'status': job.status.name,
        'payload': jsonEncode(job.toMap()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<GenerationJob>> all({int limit = 200}) async {
    final Database db = await _db.database;
    final List<Map<String, Object?>> rows = await db.query(
      'generation_jobs',
      orderBy: 'createdAt DESC',
      limit: limit,
    );
    return rows.map((r) => GenerationJob.fromMap(
          jsonDecode(r['payload'] as String) as Map<String, Object?>,
        )).toList();
  }

  /// 清理工作副本时保留所有历史任务的输入，包括作品列表分页之外的记录。
  Future<Set<String>> allSourcePaths() async {
    final Database db = await _db.database;
    final List<Map<String, Object?>> rows = await db.query(
      'generation_jobs',
      columns: <String>['payload'],
    );
    final Set<String> paths = <String>{};
    for (final Map<String, Object?> row in rows) {
      final Map<String, Object?> payload =
          jsonDecode(row['payload'] as String) as Map<String, Object?>;
      final String? path = payload['sourceLocalPath'] as String?;
      if (path != null && path.isNotEmpty) paths.add(path);
    }
    return paths;
  }

  Future<GenerationJob?> getById(String jobId) async {
    final Database db = await _db.database;
    final List<Map<String, Object?>> rows = await db.query(
      'generation_jobs',
      where: 'jobId = ?',
      whereArgs: <Object?>[jobId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return GenerationJob.fromMap(jsonDecode(rows.first['payload'] as String) as Map<String, Object?>);
  }

  Future<void> delete(String jobId) async {
    final Database db = await _db.database;
    await db.delete('generation_jobs', where: 'jobId = ?', whereArgs: <Object?>[jobId]);
  }

  /// 批量删除记录（只删本地记录，不动相册图片）。
  Future<int> deleteMany(Iterable<String> jobIds) async {
    if (jobIds.isEmpty) return 0;
    final Database db = await _db.database;
    final List<String> ids = jobIds.toList();
    int removed = 0;
    for (final String id in ids) {
      removed += await db.delete(
        'generation_jobs',
        where: 'jobId = ?',
        whereArgs: <Object?>[id],
      );
    }
    return removed;
  }

  /// 删除创建时间早于 [cutoff] 的记录，返回删除条数。
  Future<int> deleteOlderThan(DateTime cutoff) async {
    final Database db = await _db.database;
    return db.delete(
      'generation_jobs',
      where: 'createdAt < ?',
      whereArgs: <Object?>[cutoff.toIso8601String()],
    );
  }

  Future<int> count() async {
    final Database db = await _db.database;
    final List<Map<String, Object?>> rows = await db.rawQuery('SELECT COUNT(*) AS c FROM generation_jobs');
    return (rows.first['c'] as int?) ?? 0;
  }
}
