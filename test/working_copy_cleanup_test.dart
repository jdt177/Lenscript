import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lenscript/core/media/working_copy_cleanup.dart';
import 'package:lenscript/core/storage/app_database.dart';
import 'package:lenscript/core/storage/history_repository.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  test('保留第 201 条历史输入、草稿及当前和待处理队列输入', () async {
    final Directory input = await Directory.systemTemp.createTemp('lenscript-input-');
    addTearDown(() => input.delete(recursive: true));
    final ChangeNotifier changes = ChangeNotifier();
    addTearDown(changes.dispose);
    final File old = _write(input, 'old-history.jpg');
    final File draft = _write(input, 'draft.jpg');
    final File current = _write(input, 'current.jpg');
    final File pending = _write(input, 'pending.jpg');
    final File orphan = _write(input, 'orphan.jpg');
    final HistoryRepository history = HistoryRepository(db: _HistoryDatabase(<String>[
      for (int i = 0; i < 200; i++) '${input.path}/recent-$i.jpg',
      old.path,
    ]));
    expect((await history.all()).length, 200);
    expect((await history.allSourcePaths()).length, 201);

    final int removed = await WorkingCopyCleanup().clear(
      inputDirectory: () async => input,
      historyPaths: history.allSourcePaths,
      livePaths: () => <String>[draft.path, current.path, pending.path],
      liveChanges: changes,
    );

    expect(removed, 1);
    for (final File file in <File>[old, draft, current, pending]) {
      expect(file.existsSync(), isTrue, reason: file.path);
    }
    expect(orphan.existsSync(), isFalse);
  });

  test('清理保留已在写入、清理期间完成的导入及短暂存在的队列引用', () async {
    final Directory input = await Directory.systemTemp.createTemp('lenscript-input-');
    addTearDown(() => input.delete(recursive: true));
    final ChangeNotifier changes = ChangeNotifier();
    addTearDown(changes.dispose);
    final WorkingCopyCleanup cleanup = WorkingCopyCleanup();
    final Completer<void> finishFirstImport = Completer<void>();
    final File inProgress = File('${input.path}/in-progress.jpg');
    final Future<void> firstImport = cleanup.protectImports((protect) async {
      protect(inProgress.path);
      inProgress.writeAsStringSync('image');
      await finishFirstImport.future;
    });
    final File queued = _write(input, 'becomes-queued.jpg');
    final File orphan = _write(input, 'orphan.jpg');
    final List<String> live = <String>[];
    final Completer<Set<String>> history = Completer<Set<String>>();
    final Future<int> clearing = cleanup.clear(
      inputDirectory: () async => input,
      historyPaths: () => history.future,
      livePaths: () => live,
      liveChanges: changes,
    );

    live.add(queued.path);
    changes.notifyListeners();
    live.clear();
    changes.notifyListeners();
    final File newImport = File('${input.path}/new-import.jpg');
    await cleanup.protectImports((protect) async {
      protect(newImport.path);
      await newImport.writeAsString('image');
    });
    history.complete(<String>{});
    expect(await clearing, 1);
    finishFirstImport.complete();
    await firstImport;

    expect(inProgress.existsSync(), isTrue);
    expect(newImport.existsSync(), isTrue);
    expect(queued.existsSync(), isTrue);
    expect(orphan.existsSync(), isFalse);
  });
}

File _write(Directory directory, String name) => File('${directory.path}/$name')
  ..writeAsStringSync('image');

class _HistoryDatabase implements AppDatabase {
  _HistoryDatabase(List<String> paths) : _database = _JobTable(paths);

  final Database _database;

  @override
  Future<Database> get database async => _database;

  @override
  Future<void> close() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _JobTable implements Database {
  _JobTable(this.paths);

  final List<String> paths;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #query) return super.noSuchMethod(invocation);
    final int? limit = invocation.namedArguments[#limit] as int?;
    final Iterable<String> result = limit == null ? paths : paths.take(limit);
    return Future<List<Map<String, Object?>>>.value(<Map<String, Object?>>[
      for (final String path in result)
        <String, Object?>{'payload': jsonEncode(<String, Object?>{'sourceLocalPath': path})},
    ]);
  }
}
