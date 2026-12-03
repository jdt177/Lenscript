import 'package:flutter/services.dart';

import 'generation_queue.dart';

/// 把生成队列映射到 Android 前台服务通知（通知栏显示进度；配合前台服务可在后台继续跑）。
class QueueNotification {
  QueueNotification._();

  static const MethodChannel _channel =
      MethodChannel('com.lenscript/queue_service');
  static String _lastSignature = '';
  static bool _syncing = false;
  static bool _dirty = false;

  static void bind(GenerationQueueController queue) {
    queue.addListener(() => _sync(queue));
  }

  static Future<void> _sync(GenerationQueueController queue) async {
    _dirty = true;
    if (_syncing) return;
    _syncing = true;
    try {
      while (_dirty) {
        _dirty = false;
        try {
          await _update(queue);
        } catch (_) {
          // 通知失败不影响生成。
        }
      }
    } finally {
      _syncing = false;
    }
  }

  static Future<void> _update(GenerationQueueController queue) async {
    if (!queue.isBusy) {
      if (_lastSignature.isNotEmpty) {
        await _channel.invokeMethod<void>('stop');
        _lastSignature = '';
      }
      return;
    }
    final int total = queue.total;
    final int done = queue.done;
    final int running = queue.running.length;
    final int pending = queue.pending.length;
    final int retries = queue.pending.where((item) => item.retryAt != null).length;
    final String signature = '$done/$total/$running/$pending/$retries';
    if (signature == _lastSignature) return;
    if (_lastSignature.isEmpty) {
      await _channel.invokeMethod<void>('requestNotificationPermission');
    }
    final String waiting = retries == 0 ? '等待 $pending' : '等待 $pending（$retries 张限流重试）';
    await _channel.invokeMethod<void>('show', <String, Object?>{
      'total': total,
      'done': done,
      'title': 'Lenscript 队列 · 已结束 $done/$total',
      'body': '运行 $running · $waiting',
    });
    _lastSignature = signature;
  }
}
