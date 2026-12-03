import 'dart:io';

import 'package:flutter/foundation.dart';

/// Tracks imports while files are being written and removes only unreferenced copies.
class WorkingCopyCleanup {
  final Set<String> _importing = <String>{};
  final Set<Set<String>> _cleanups = <Set<String>>{};

  Future<T> protectImports<T>(
    Future<T> Function(void Function(String path) protect) operation,
  ) async {
    final Set<String> paths = <String>{};
    try {
      return await operation((String path) {
        final String key = _pathKey(path);
        paths.add(key);
        _importing.add(key);
        for (final Set<String> cleanup in _cleanups) {
          cleanup.add(key);
        }
      });
    } finally {
      _importing.removeAll(paths);
    }
  }

  Future<int> clear({
    required Future<Directory> Function() inputDirectory,
    required Future<Set<String>> Function() historyPaths,
    required Iterable<String> Function() livePaths,
    required Listenable liveChanges,
  }) async {
    final Set<String> protected = <String>{..._importing};
    void captureLivePaths() => protected.addAll(livePaths().map(_pathKey));

    _cleanups.add(protected);
    liveChanges.addListener(captureLivePaths);
    try {
      captureLivePaths();
      final Directory input = await inputDirectory();
      if (!await input.exists()) return 0;
      protected.addAll((await historyPaths()).map(_pathKey));

      int removed = 0;
      await for (final FileSystemEntity entity in input.list(followLinks: false)) {
        if (entity is! File || protected.contains(_pathKey(entity.path))) continue;
        try {
          // Keep the reference check and deletion in the same event-loop turn.
          entity.deleteSync();
          removed++;
        } on PathNotFoundException {
          // Another cleanup already removed this copy.
        }
      }
      return removed;
    } finally {
      liveChanges.removeListener(captureLivePaths);
      _cleanups.remove(protected);
    }
  }

  static String _pathKey(String path) {
    final String normalized = File(path).absolute.uri.normalizePath().toFilePath();
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }
}
