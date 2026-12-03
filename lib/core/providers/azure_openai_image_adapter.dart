import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart' hide CancelToken;

import '../models/provider_profile.dart';
import 'adapter_utils.dart';
import 'image_edit_adapter.dart';

/// Azure OpenAI 图像编辑适配器。
/// 端点为 {base}/openai/deployments/{deployment}/images/edits?api-version=...
/// 鉴权使用 `api-key` 头（不是 Bearer）。deployment 取「模型 ID」字段。
/// api-version 默认 2025-04-01-preview，可在 settings['api_version'] 覆盖。
class AzureOpenAiImageAdapter implements ImageEditAdapter {
  AzureOpenAiImageAdapter({required this.resolveCredential, Dio? dio})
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
  String get protocolId => 'azure_openai';

  String _base(ProviderProfile p) {
    final String b = stripTrailingSlash(p.baseUrl);
    return b;
  }

  String _apiVersion(ProviderProfile p) {
    final Object? v = p.settings['api_version'];
    final String s = v is String ? v.trim() : '';
    return s.isEmpty ? '2025-04-01-preview' : s;
  }

  String _deployment(ProviderProfile p) {
    final String m = p.modelId.trim();
    return m;
  }

  Map<String, String> _authHeaders(String key) => <String, String>{
        'api-key': key,
      };

  @override
  Future<ConnectionTestResult> checkConnection(ProviderProfile profile) async {
    if (profile.baseUrl.trim().isEmpty) {
      return const ConnectionTestResult(ok: false, message: '请先填写 Azure 资源端点（https://你的资源名.openai.azure.com）。');
    }
    final String? key = await resolveCredential(profile.credentialId);
    if (key == null || key.isEmpty) {
      return const ConnectionTestResult(ok: false, message: '未找到 API Key，请先保存凭证。');
    }
    final String v = _apiVersion(profile);
    try {
      final Response<dynamic> resp = await _dio.get<dynamic>(
        '${_base(profile)}/openai/models?api-version=$v',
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
        message: mapDioError(e, notFoundHint: '接口不存在（404）：请检查资源端点与 api-version。'),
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
    final String url =
        '${_base(profile)}/openai/deployments/${_deployment(profile)}/images/edits?api-version=${_apiVersion(profile)}';
    final FormData form = FormData.fromMap(<String, dynamic>{
      'prompt': request.resolvedPrompt,
      'n': 1,
      if ((request.supportedOptions['size'] as String?)?.isNotEmpty == true)
        'size': request.supportedOptions['size'],
      'image': await MultipartFile.fromFile(
        request.inputImagePath,
        filename: 'input.png',
      ),
    });
    await cancelToken.waitForSubmission();
    bool submitting = true;
    try {
      final Response<dynamic> resp = await _dio.post<dynamic>(
        url,
        data: form,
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
        message: mapDioError(e, notFoundHint: '部署或接口不存在（404）：请检查「模型 ID=部署名」与 api-version。'),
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
    final String? revised = first['revised_prompt'] as String?;
    if (b64 != null && b64.isNotEmpty) {
      final Uint8List bytes = base64Decode(b64);
      if (bytes.isEmpty) throw AdapterException('empty_image', '返回的图片数据为空。');
      return EditResult(bytes: bytes, mimeType: 'image/png', revisedPrompt: revised);
    }
    if (url != null && url.isNotEmpty) {
      final Uint8List bytes = await downloadImageBytes(_dio, url, cancelToken: cancelToken);
      return EditResult(bytes: bytes, mimeType: 'image/png', revisedPrompt: revised);
    }
    throw AdapterException('no_image', '响应中既没有 b64_json 也没有图片 URL。');
  }
}
