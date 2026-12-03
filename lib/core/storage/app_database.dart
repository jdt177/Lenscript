import 'dart:async';

import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// 本地 SQLite 数据库（历史任务、自定义 Skill）。
/// schemaVersion 便于后续迁移，不因升级丢失历史。缓存与正式作品分表隔离。
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  Database? _db;
  static const int schemaVersion = 1;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    final String path = '${dir.path}/lenscript.db';
    _db = await openDatabase(
      path,
      version: schemaVersion,
      onCreate: _onCreate,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE generation_jobs (
        jobId TEXT PRIMARY KEY,
        createdAt TEXT NOT NULL,
        updatedAt TEXT NOT NULL,
        status TEXT NOT NULL,
        payload TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE custom_skills (
        id TEXT PRIMARY KEY,
        updatedAt TEXT NOT NULL,
        payload TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_jobs_created ON generation_jobs(createdAt DESC)');
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
