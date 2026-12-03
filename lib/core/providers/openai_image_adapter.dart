import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart' hide CancelToken;

import '../models/provider_profile.dart';
import 'adapter_utils.dart'
    show mapEditRequestError, mapEditResponseError, parseGeneratedImage, stripTrailingSlash;
import 'image_edit_adapter.dart';

/// OpenAI Images Edits 协议适配器（multipart 上传，支持 b64_json 或 URL 返回）。
class OpenAiImageEditAdapter implements ImageEditAdapter {
  OpenAiImageEditAdapter({
    required this.resolveCredential,
    Dio? dio,
    Dio? downloadDio,
  }) : _dio = dio ?? _newClient(),
       _downloadDio = downloadDio ?? _newClient();

  final CredentialResolver resolveCredential;
  final Dio _dio;

  // 结果 URL 由服务返回。独立客户端避免继承 API 客户端的头和拦截器。
  final Dio _downloadDio;
  static const Set<int> _redirectStatuses = <int>{301, 302, 303, 307, 308};
  static const int _maxDownloadRedirects = 3;

  static Dio _newClient() => Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 30),
    receiveTimeout: const Duration(seconds: 180),
    sendTimeout: const Duration(seconds: 180),
  ));

  @override
  String get protocolId => 'openai_images';

  static bool _isHttpUrl(Uri uri) =>
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.hasAuthority &&
      uri.host.isNotEmpty &&
      !uri.authority.contains('@') &&
      uri.port >= 1 &&
      uri.port <= 65535;

  String _endpoint(ProviderProfile profile, String path) {
    final Uri? base = Uri.tryParse(profile.baseUrl.trim());
    if (base == null || !_isHttpUrl(base) || base.hasQuery || base.hasFragment) {
      throw AdapterException('bad_base_url', '请检查 Base URL（例如 https://api.openai.com/v1）。');
    }
    return '${stripTrailingSlash(base.toString())}$path';
  }

  Options _apiOptions(String key) => Options(
    headers: <String, String>{HttpHeaders.authorizationHeader: 'Bearer $key'},
    followRedirects: false,
  );

  @override
  Future<ConnectionTestResult> checkConnection(ProviderProfile profile) async {
    try {
      final String endpoint = _endpoint(profile, '/models');
      final String? key = await resolveCredential(profile.credentialId);
      if (key == null || key.isEmpty) {
        return const ConnectionTestResult(ok: false, message: '未找到 API Key，请先保存凭证。');
      }
      final Response<dynamic> resp = await _dio.get<dynamic>(
        endpoint,
        options: _apiOptions(key),
      );
      final bool ok = resp.statusCode == 200;
      return ConnectionTestResult(
        ok: ok,
        message: ok ? '鉴权与网络链路正常（仅验证连接，未验证图像编辑能力）。' : '服务返回 ${resp.statusCode}。',
        httpStatus: resp.statusCode,
      );
    } on AdapterException catch (e) {
      return ConnectionTestResult(ok: false, message: e.message);
    } on DioException catch (e) {
      return ConnectionTestResult(
        ok: false,
        message: _mapDioError(e),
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
    cancelToken.throwIfCancelled();
    final String endpoint = _endpoint(profile, '/images/edits');
    final String? key = await resolveCredential(profile.credentialId);
    cancelToken.throwIfCancelled();
    if (key == null || key.isEmpty) {
      throw AdapterException('missing_credential', '未配置 API Key，请前往设置添加。');
    }

    final MultipartFile image = await _uploadFile(request.inputImagePath);
    cancelToken.throwIfCancelled();
    final FormData form = FormData.fromMap(<String, dynamic>{
      'model': request.modelId,
      'prompt': request.resolvedPrompt,
      'n': 1,
      if ((request.supportedOptions['size'] as String?)?.isNotEmpty == true)
        'size': request.supportedOptions['size'],
      'image': image,
    });

    await cancelToken.waitForSubmission();
    bool submitting = true;
    try {
      final Response<dynamic> resp = await _dio.post<dynamic>(
        endpoint,
        data: form,
        cancelToken: cancelToken.dioToken,
        options: _apiOptions(key),
      );
      submitting = false;
      cancelToken.throwIfCancelled();
      return await parseGeneratedImage(resp, (data) => _parseResponse(data, cancelToken));
    } on DioException catch (e) {
      cancelToken.throwIfCancelled();
      throw mapEditRequestError(
        e,
        failureStage: submitting ? 'submission' : 'download',
        message: _mapDioError(e),
      );
    }
  }

  static String? _imageMime(List<int> bytes) => switch (bytes) {
    [0xff, 0xd8, 0xff, ...] => 'image/jpeg',
    [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, ...] => 'image/png',
    [0x52, 0x49, 0x46, 0x46, _, _, _, _, 0x57, 0x45, 0x42, 0x50, ...] => 'image/webp',
    _ => null,
  };

  Future<MultipartFile> _uploadFile(String path) async {
    final RandomAccessFile file = await File(path).open();
    final Uint8List prefix;
    try {
      prefix = await file.read(12);
    } finally {
      await file.close();
    }
    final String? detected = _imageMime(prefix);
    final DioMediaType contentType = detected != null
        ? DioMediaType.parse(detected)
        : MultipartFile.lookupMediaType(path) ?? DioMediaType('application', 'octet-stream');
    final String filename = switch (contentType.mimeType) {
      'image/jpeg' => 'input.jpg',
      'image/png' => 'input.png',
      'image/webp' => 'input.webp',
      _ => 'input',
    };
    return MultipartFile.fromFile(path, filename: filename, contentType: contentType);
  }

  Future<EditResult> _parseResponse(dynamic data, CancelToken cancelToken) async {
    if (data is! Map) {
      throw AdapterException('bad_response', '响应格式错误：不是 JSON 对象。');
    }
    final dynamic items = data['data'];
    if (items is! List || items.isEmpty) {
      throw AdapterException('empty_result', '模型未返回任何图片结果。');
    }
    final dynamic first = items.first;
    if (first is! Map) {
      throw AdapterException('bad_response', '响应格式错误：图片结果不是 JSON 对象。');
    }
    final dynamic b64 = first['b64_json'];
    final dynamic url = first['url'];
    final dynamic prompt = first['revised_prompt'];
    final String? revisedPrompt = prompt is String ? prompt : null;

    final Uint8List bytes;
    if (b64 is String && b64.isNotEmpty) {
      try {
        bytes = base64Decode(b64);
      } on FormatException {
        throw AdapterException('bad_response', '返回的图片数据编码无效。');
      }
    } else if (url is String && url.isNotEmpty) {
      bytes = await _downloadImage(url, cancelToken);
    } else {
      throw AdapterException('no_image', '响应中既没有 b64_json 也没有图片 URL。');
    }
    if (bytes.isEmpty) throw AdapterException('empty_image', '返回的图片数据为空。');
    return EditResult(
      bytes: bytes,
      mimeType: _imageMime(bytes) ?? 'image/png',
      revisedPrompt: revisedPrompt,
    );
  }

  Future<Uint8List> _downloadImage(String url, CancelToken cancelToken) async {
    Uri? uri = Uri.tryParse(url);
    for (int redirects = 0; redirects <= _maxDownloadRedirects; redirects++) {
      if (uri == null || !_isHttpUrl(uri) || uri.hasFragment) {
        throw AdapterException('bad_url', '结果图片 URL 非法。', failureStage: 'download');
      }
      cancelToken.throwIfCancelled();
      final Response<List<int>> response = await _downloadDio.getUri<List<int>>(
        uri,
        cancelToken: cancelToken.dioToken,
        options: Options(
          responseType: ResponseType.bytes,
          followRedirects: false,
          validateStatus: (status) =>
              status != null &&
              ((status >= 200 && status < 300) || _redirectStatuses.contains(status)),
        ),
      );
      cancelToken.throwIfCancelled();
      if (_redirectStatuses.contains(response.statusCode)) {
        final String? location = response.headers.value(HttpHeaders.locationHeader);
        final Uri? next = location == null || location.isEmpty ? null : Uri.tryParse(location);
        uri = next == null ? null : uri.resolveUri(next);
        continue;
      }
      final List<int>? bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw mapEditResponseError(
          response, 'empty_image', '下载结果图片失败：内容为空。', failureStage: 'download',
        );
      }
      if (bytes.length > 30 * 1024 * 1024) {
        throw mapEditResponseError(
          response, 'too_large', '结果图片超过大小限制。', failureStage: 'download',
        );
      }
      return Uint8List.fromList(bytes);
    }
    throw AdapterException(
      'too_many_redirects', '结果图片下载重定向次数过多。', failureStage: 'download',
    );
  }

  String _mapDioError(DioException e) {
    final int? status = e.response?.statusCode;
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return '请求超时，请检查网络或稍后重试。';
      case DioExceptionType.connectionError:
        return '网络连接失败，请检查网络与 Base URL。';
      case DioExceptionType.badCertificate:
        return 'TLS 证书校验失败，请确认服务 HTTPS 证书有效。';
      case DioExceptionType.cancel:
        return '请求已取消。';
      case DioExceptionType.badResponse:
        switch (status) {
          case 401:
          case 403:
            return '鉴权失败（$status）：请检查 API Key 是否正确或有权限。';
          case 404:
            return '接口不存在（404）：该服务可能不支持 /images/edits 图像编辑协议。';
          case 413:
            return '文件过大（413）：请降低图片尺寸后重试。';
          case 429:
            return '触发限流（429）：请稍后重试。';
          default:
            if (status != null && status >= 500) {
              return '服务端错误（$status）：请稍后重试。';
            }
            return '请求失败：HTTP $status。';
        }
      case DioExceptionType.unknown:
        return '网络异常，请检查当前连接。';
    }
  }
}
