import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart' as dio;

import '../models/provider_profile.dart';

/// 从安全存储解析 API Key 的回调（Key 不进入请求快照与持久化日志）。
typedef CredentialResolver = Future<String?> Function(String? credentialId);

/// 可取消令牌（用于取消本地重试与 UI 等待；远程已受理不代表服务商取消计费）。
class CancelToken {
  CancelToken({this.beforeSubmission});

  /// 调度器在远端提交前检查冷却时间与模型限速。
  final Future<void> Function()? beforeSubmission;
  final dio.CancelToken dioToken = dio.CancelToken();

  bool get isCancelled => dioToken.isCancelled;

  void cancel() {
    if (!isCancelled) dioToken.cancel();
  }

  void throwIfCancelled() {
    if (isCancelled) {
      throw AdapterException('cancelled', '已取消本地等待。');
    }
  }

  Future<void> waitForSubmission() async {
    throwIfCancelled();
    await beforeSubmission?.call();
    throwIfCancelled();
  }

  Future<void> delay(Duration duration) async {
    throwIfCancelled();
    final Completer<void> elapsed = Completer<void>();
    final Timer timer = Timer(duration, elapsed.complete);
    try {
      await Future.any<void>(<Future<void>>[elapsed.future, dioToken.whenCancel]);
      throwIfCancelled();
    } finally {
      timer.cancel();
    }
  }
}

/// 一次图像编辑请求。注意：原始 API Key 不属于请求，也不能写入持久化任务日志。
class EditRequest {
  const EditRequest({
    required this.jobId,
    required this.inputImagePath,
    required this.resolvedPrompt,
    required this.modelId,
    this.negativePrompt,
    this.supportedOptions = const <String, Object?>{},
  });

  final String jobId;
  final String inputImagePath;
  final String resolvedPrompt;
  final String modelId;
  final String? negativePrompt;
  final Map<String, Object?> supportedOptions;
}

/// 适配器返回：成功时给出图片字节与 MIME，失败抛 [AdapterException]。
class EditResult {
  const EditResult({required this.bytes, required this.mimeType, this.revisedPrompt});

  final Uint8List bytes;
  final String mimeType;
  final String? revisedPrompt;
}

class ConnectionTestResult {
  const ConnectionTestResult({
    required this.ok,
    required this.message,
    this.httpStatus,
  });

  final bool ok;
  final String message;
  final int? httpStatus;
}

/// 已脱敏的适配器异常：不包含 Key、不包含 base64 原图。
class AdapterException implements Exception {
  AdapterException(
    this.code,
    this.message, {
    this.httpStatus,
    this.requestId,
    this.failureStage,
    this.retryableSubmission = false,
    this.retryAfter,
  });

  final String code;
  final String message;
  final int? httpStatus;
  final String? requestId;

  /// 能确认失败位置时，记录 submission、generation 或 download。
  final String? failureStage;

  /// 首次提交明确被服务限流拒绝，可以重新提交。
  final bool retryableSubmission;

  /// 服务端对可重提请求给出的最短等待时间。
  final Duration? retryAfter;

  @override
  String toString() => 'AdapterException($code, $message)';
}

/// 所有图像编辑协议的统一接口。禁止在 Flutter 页面层拼接请求 JSON / URL。
abstract interface class ImageEditAdapter {
  String get protocolId;

  /// 仅验证认证与链路，不代表图像编辑已通过。
  Future<ConnectionTestResult> checkConnection(ProviderProfile profile);

  /// 真正执行一次图像编辑。可能产生 API 费用，须由用户主动触发。
  Future<EditResult> editImage(
    EditRequest request, {
    required ProviderProfile profile,
    required CancelToken cancelToken,
  });
}
