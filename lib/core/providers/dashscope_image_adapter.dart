import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart' hide CancelToken;

import '../models/provider_profile.dart';
import 'adapter_utils.dart';
import 'image_edit_adapter.dart';

/// 阿里云百炼 · 通义万相 图像编辑适配器（异步任务）。
/// 提交：POST {base}/api/v1/services/aigc/image2image/image-synthesis
///   头：Authorization: Bearer `<key>`，X-DashScope-Async: enable
/// 轮询：GET  {base}/api/v1/tasks/{task_id}
/// 取图：output.results[0].url
/// 说明：DashScope 图像编辑通常要求公网可访问的图片 URL；本适配器会把本地图片
/// 转为 base64 data URI 尝试提交，若服务端拒绝，请改用支持公网 URL 的方式。
class DashScopeWanxAdapter implements ImageEditAdapter {
  DashScopeWanxAdapter({required this.resolveCredential, Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 30),
              receiveTimeout: const Duration(seconds: 60),
              sendTimeout: const Duration(seconds: 120),
              validateStatus: (int? s) => s != null && s >= 200 && s < 300,
            ));

  final CredentialResolver resolveCredential;
  final Dio _dio;

  @override
  String get protocolId => 'dashscope_wanx';

  String _base(ProviderProfile p) {
    final String b = stripTrailingSlash(p.baseUrl);
    return b.isEmpty ? 'https://dashscope.aliyuncs.com' : b;
  }

  String _model(ProviderProfile p) {
    final String m = p.modelId.trim();
    return m.isEmpty ? 'wanx2.1-imageedit' : m;
  }

  String _function(ProviderProfile p) {
    final Object? v = p.settings['function'];
    final String s = v is String ? v.trim() : '';
    return s.isEmpty ? 'description_edit' : s;
  }

  Map<String, String> _headers(String key) => <String, String>{
        'Authorization': 'Bearer $key',
        'X-DashScope-Async': 'enable',
        'Content-Type': 'application/json',
      };

  @override
  Future<ConnectionTestResult> checkConnection(ProviderProfile profile) async {
    final String? key = await resolveCredential(profile.credentialId);
    if (key == null || key.isEmpty) {
      return const ConnectionTestResult(ok: false, message: '未找到 API Key，请先保存凭证。');
    }
    try {
      final Response<dynamic> resp = await _dio.get<dynamic>(
        '${_base(profile)}/api/v1/tasks?page_no=1&page_size=1',
        options: Options(headers: <String, String>{'Authorization': 'Bearer $key'}),
      );
      final bool ok = resp.statusCode == 200;
      return ConnectionTestResult(
        ok: ok,
        message: ok ? '鉴权与网络链路正常（仅验证连接，未验证图像编辑能力）。' : '服务返回 ${resp.statusCode}。',
        httpStatus: resp.statusCode,
      );
    } on DioException catch (e) {
      return ConnectionTestResult(
        ok: false,
        message: mapDioError(e, notFoundHint: '百炼任务接口不可用（404）：请检查 Base URL（默认 https://dashscope.aliyuncs.com）。'),
        httpStatus: e.response?.statusCode,
      );
    }
  }

  @override
  Future<EditResult> editImage(
    EditRequest request, {
    required ProviderProfile profile,
    required CancelToken cancelToken,
  }) async {
    final String? key = await resolveCredential(profile.credentialId);
    if (key == null || key.isEmpty) {
      throw AdapterException('missing_credential', '未配置 API Key，请前往设置添加。');
    }
    cancelToken.throwIfCancelled();
    final Uint8List inputBytes = await File(request.inputImagePath).readAsBytes();
    final String dataUri =
        'data:${mimeOfPath(request.inputImagePath)};base64,${base64Encode(inputBytes)}';
    final Map<String, dynamic> body = <String, dynamic>{
      'model': _model(profile),
      'input': <String, dynamic>{
        'function': _function(profile),
        'prompt': request.resolvedPrompt,
        'base_image_url': dataUri,
      },
      'parameters': <String, dynamic>{
        'n': 1,
      },
    };
    await cancelToken.waitForSubmission();
    bool submitting = true;
    try {
      final Response<dynamic> resp = await _dio.post<dynamic>(
        '${_base(profile)}/api/v1/services/aigc/image2image/image-synthesis',
        data: body,
        cancelToken: cancelToken.dioToken,
        options: Options(headers: _headers(key)),
      );
      submitting = false;
      cancelToken.throwIfCancelled();
      return await _handleSubmit(resp, key, profile, cancelToken);
    } on DioException catch (e) {
      cancelToken.throwIfCancelled();
      throw mapEditRequestError(
        e,
        failureStage: submitting ? 'submission' : 'generation',
        message: mapDioError(e, notFoundHint: '接口不存在（404）：请检查 Base URL 与模型 ID。'),
      );
    }
  }

  Future<EditResult> _handleSubmit(
    Response<dynamic> response,
    String key,
    ProviderProfile profile,
    CancelToken cancelToken,
  ) async {
    final Object? data = response.data;
    if (data is! Map) {
      throw mapEditResponseError(
        response, 'bad_response', '响应格式错误：不是 JSON 对象。',
        failureStage: 'submission',
      );
    }
    final dynamic output = data['output'];
    String? taskId;
    if (output is Map) {
      taskId = output['task_id'] as String?;
      // 少数情况下同步直接返回结果
      final EditResult? direct = await _tryParseResults(output, cancelToken);
      if (direct != null) return direct;
    }
    if (taskId == null || taskId.isEmpty) {
      throw mapEditResponseError(
        response, 'submit_failed', '提交任务失败：服务未返回任务 ID。',
        failureStage: 'submission',
      );
    }
    // 轮询
    for (int i = 0; i < 90; i++) {
      await cancelToken.delay(const Duration(seconds: 2));
      final Response<dynamic> resp = await _dio.get<dynamic>(
        '${_base(profile)}/api/v1/tasks/$taskId',
        cancelToken: cancelToken.dioToken,
        options: Options(headers: <String, String>{'Authorization': 'Bearer $key'}),
      );
      final dynamic body = resp.data;
      if (body is! Map) continue;
      final dynamic out = body['output'];
      if (out is! Map) continue;
      final String status = (out['task_status'] as String?) ?? '';
      if (status == 'SUCCEEDED') {
        final EditResult? r = await _tryParseResults(out, cancelToken);
        if (r != null) return r;
        throw mapEditResponseError(
          resp, 'no_image', '任务成功但未解析到结果图片 URL。',
          failureStage: 'generation',
        );
      }
      if (status == 'FAILED' || status == 'CANCELED' || status == 'UNKNOWN') {
        throw mapEditResponseError(
          resp, 'task_failed', '远端任务未能生成图片（$status）。',
          failureStage: 'generation',
        );
      }
    }
    throw AdapterException(
      'timeout', '任务超时（约 3 分钟）：请稍后在百炼控制台查看。',
      requestId: responseRequestId(response),
      failureStage: 'generation',
    );
  }

  Future<EditResult?> _tryParseResults(dynamic output, CancelToken cancelToken) async {
    if (output is! Map) return null;
    final dynamic results = output['results'];
    if (results is! List || results.isEmpty) return null;
    final dynamic first = results.first;
    if (first is! Map) return null;
    final String? url = first['url'] as String?;
    if (url == null || url.isEmpty) return null;
    try {
      final Uint8List bytes = await downloadImageBytes(_dio, url, cancelToken: cancelToken);
      return EditResult(bytes: bytes, mimeType: 'image/png');
    } on DioException catch (e) {
      cancelToken.throwIfCancelled();
      throw mapEditRequestError(e, failureStage: 'download');
    }
  }
}
