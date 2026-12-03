import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart' hide CancelToken;

import '../models/provider_profile.dart';
import 'adapter_utils.dart';
import 'image_edit_adapter.dart';

/// 火山引擎方舟 · 即梦 Seedream 图像编辑适配器。
/// 端点：POST {base}/api/v3/images/generations，鉴权 Bearer。
/// 输入图片以 base64 data URI 放入 image 字段，返回 b64_json 或图片 URL。
class VolcengineSeedreamAdapter implements ImageEditAdapter {
  VolcengineSeedreamAdapter({required this.resolveCredential, Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 30),
              receiveTimeout: const Duration(seconds: 180),
              sendTimeout: const Duration(seconds: 180),
              validateStatus: (int? s) => s != null && s >= 200 && s < 300,
            ));

  final CredentialResolver resolveCredential;
  final Dio _dio;

  @override
  String get protocolId => 'volcengine_seedream';

  String _base(ProviderProfile p) {
    final String b = stripTrailingSlash(p.baseUrl);
    return b.isEmpty ? 'https://ark.cn-beijing.volces.com' : b;
  }

  String _model(ProviderProfile p) {
    final String m = p.modelId.trim();
    return m.isEmpty ? 'doubao-seededit-3-0-i2i-250628' : m;
  }

  Map<String, String> _authHeaders(String key) => <String, String>{
        'Authorization': 'Bearer $key',
      };

  @override
  Future<ConnectionTestResult> checkConnection(ProviderProfile profile) async {
    final String? key = await resolveCredential(profile.credentialId);
    if (key == null || key.isEmpty) {
      return const ConnectionTestResult(ok: false, message: '未找到 API Key，请先保存凭证。');
    }
    try {
      final Response<dynamic> resp = await _dio.get<dynamic>(
        '${_base(profile)}/api/v3/models',
        options: Options(headers: _authHeaders(key)),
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
        message: mapDioError(e, notFoundHint: '模型或接口不存在（404）：请检查模型 ID（可用推理接入点 ep-xxx 或模型名）。'),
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
      'prompt': request.resolvedPrompt,
      'image': dataUri,
      'response_format': 'b64_json',
      if ((request.supportedOptions['size'] as String?)?.isNotEmpty == true)
        'size': request.supportedOptions['size'],
    };
    await cancelToken.waitForSubmission();
    bool submitting = true;
    try {
      final Response<dynamic> resp = await _dio.post<dynamic>(
        '${_base(profile)}/api/v3/images/generations',
        data: body,
        cancelToken: cancelToken.dioToken,
        options: Options(headers: _authHeaders(key)),
      );
      submitting = false;
      cancelToken.throwIfCancelled();
      return await parseGeneratedImage(resp, (data) => _parseResponse(data, cancelToken));
    } on DioException catch (e) {
      cancelToken.throwIfCancelled();
      throw mapEditRequestError(
        e,
        failureStage: submitting ? 'submission' : 'download',
        message: mapDioError(e, notFoundHint: '模型或接口不存在（404）：请检查模型 ID（可用推理接入点 ep-xxx 或模型名）。'),
      );
    }
  }

  Future<EditResult> _parseResponse(dynamic data, CancelToken cancelToken) async {
    if (data is! Map) {
      throw AdapterException('bad_response', '响应格式错误：不是 JSON 对象。');
    }
    final List<dynamic>? items = data['data'] as List<dynamic>?;
    if (items == null || items.isEmpty) {
      throw AdapterException('empty_result', '模型未返回任何图片结果。');
    }
    final Map<dynamic, dynamic> first = items.first as Map<dynamic, dynamic>;
    final String? b64 = first['b64_json'] as String?;
    final String? url = first['url'] as String?;
    if (b64 != null && b64.isNotEmpty) {
      final Uint8List bytes = base64Decode(b64);
      if (bytes.isEmpty) throw AdapterException('empty_image', '返回的图片数据为空。');
      return EditResult(bytes: bytes, mimeType: 'image/png');
    }
    if (url != null && url.isNotEmpty) {
      final Uint8List bytes = await downloadImageBytes(_dio, url, cancelToken: cancelToken);
      return EditResult(bytes: bytes, mimeType: 'image/png');
    }
    throw AdapterException('no_image', '响应中既没有 b64_json 也没有图片 URL。');
  }
}
