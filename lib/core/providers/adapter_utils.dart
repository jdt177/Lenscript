import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpDate, HttpException, HttpHeaders;
import 'dart:typed_data';

import 'package:dio/dio.dart' hide CancelToken;

import 'image_edit_adapter.dart';

/// 去掉 URL 末尾的斜杠。
String stripTrailingSlash(String url) {
  var b = url.trim();
  while (b.endsWith('/')) {
    b = b.substring(0, b.length - 1);
  }
  return b;
}

/// 由文件扩展名推断 MIME 类型（用于 base64 data URI / multipart）。
String mimeOfPath(String path) {
  final String lower = path.toLowerCase();
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.webp')) return 'image/webp';
  return 'image/png';
}

/// HTTP 状态码到内部错误码的映射。
String codeForStatus(int? status) {
  if (status == null) return 'network';
  if (status == 401 || status == 403) return 'auth';
  if (status == 404) return 'protocol_unsupported';
  if (status == 413) return 'payload_too_large';
  if (status == 429) return 'rate_limited';
  if (status >= 500) return 'server_error';
  return 'http_$status';
}

/// 将 DioException 映射为面向用户的中文提示（不含 Key）。
String mapDioError(
  DioException e, {
  String notFoundHint = '接口或模型不存在（404）：请检查模型 ID 与 Base URL。',
}) {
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
      if (status == 401 || status == 403) {
        return '鉴权失败（$status）：请检查 API Key 是否正确或有权限。';
      }
      if (status == 404) return notFoundHint;
      if (status == 413) return '文件过大（413）：请降低图片尺寸后重试。';
      if (status == 429) return '触发限流（429）：请稍后重试。';
      if (status != null && status >= 500) return '服务端错误（$status）：请稍后重试。';
      return '请求失败（$status）。';
    case DioExceptionType.unknown:
      return '网络异常，请检查当前连接。';
  }
}

/// 转换编辑请求错误。只有首次提交原始 POST 的拒绝才提供重提信息。
AdapterException mapEditRequestError(
  DioException error, {
  required String failureStage,
  String? message,
  String? code,
}) {
  final Response<dynamic>? response = error.response;
  final int? status = response?.statusCode;
  if (failureStage == 'submission' &&
      (error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.transformTimeout)) {
    failureStage = 'generation';
  }
  String? rejectionMessage;
  bool retryableSubmission = false;
  if (failureStage == 'submission' &&
      error.type == DioExceptionType.badResponse &&
      error.requestOptions.method == 'POST' &&
      response != null &&
      status == 429 &&
      !response.isRedirect &&
      response.redirects.isEmpty) {
    rejectionMessage = _persistentRejectionMessage(response.data);
    retryableSubmission = rejectionMessage == null;
  }
  final String mappedCode = switch (error.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.transformTimeout => 'timeout',
    DioExceptionType.badCertificate => 'tls',
    DioExceptionType.cancel => 'cancelled',
    _ => codeForStatus(status),
  };
  return AdapterException(
    status == 429 ? 'rate_limited' : code ?? mappedCode,
    rejectionMessage ?? message ?? mapDioError(error),
    httpStatus: status,
    requestId: responseRequestId(response),
    failureStage: failureStage,
    retryableSubmission: retryableSubmission,
    retryAfter: retryableSubmission ? _retryAfter(response!.headers) : null,
  );
}

final RegExp _requestIdFormat = RegExp(r'^[A-Za-z0-9._-]{1,128}$');

String? _bodyRequestId(Object? data, String? Function(Object?) validate) {
  if (data is! Map) return null;
  for (final String key in const <String>[
    'request_id',
    'requestId',
    'RequestId',
  ]) {
    final String? id = validate(data[key]);
    if (id != null) return id;
  }
  return _bodyRequestId(data['error'], validate) ??
      _bodyRequestId(data['output'], validate) ??
      _bodyRequestId(data['ResponseMetadata'], validate);
}

String? responseRequestId(Response<dynamic>? response) {
  if (response == null) return null;
  final Map<String, dynamic> requestHeaders = response.requestOptions.headers;
  final Object? authorization = requestHeaders['authorization'];
  final Set<Object?> credentials = <Object?>{
    requestHeaders['api-key'],
    requestHeaders['x-goog-api-key'],
    if (authorization is String && authorization.startsWith('Bearer '))
      authorization.substring('Bearer '.length),
  };
  String? validate(Object? value) {
    if (value is! String) return null;
    final String id = value.trim();
    return _requestIdFormat.hasMatch(id) && !credentials.contains(id)
        ? id
        : null;
  }

  final int? status = response.statusCode;
  final String? bodyId = _bodyRequestId(
    _decodeErrorEnvelope(response.data),
    validate,
  );
  if (status != null && status >= 200 && status < 300 && bodyId != null) {
    return bodyId;
  }
  for (final String name in const <String>[
    'x-request-id',
    'x-dashscope-request-id',
    'x-tt-logid',
    'x-ms-request-id',
    'apim-request-id',
    'x-goog-request-id',
    'x-volcengine-request-id',
  ]) {
    for (final String value in response.headers[name] ?? const <String>[]) {
      final String? id = validate(value);
      if (id != null) return id;
    }
  }
  return bodyId;
}

AdapterException mapEditResponseError(
  Response<dynamic> response,
  String code,
  String message, {
  required String failureStage,
}) => AdapterException(
  code,
  message,
  httpStatus: response.statusCode,
  requestId: responseRequestId(response),
  failureStage: failureStage,
);

/// 保留成功 HTTP 响应内解析出的失败原因及请求 ID。
Future<EditResult> parseGeneratedImage(
  Response<dynamic> response,
  FutureOr<EditResult> Function(Object? data) parse,
) async {
  try {
    return await parse(response.data);
  } on AdapterException catch (error) {
    if (error.failureStage != null || error.code == 'cancelled') rethrow;
    throw mapEditResponseError(
      response,
      error.code,
      error.message,
      failureStage: 'generation',
    );
  }
}

final RegExp _authorizationError = RegExp(
  r'api[-_ ]?key[-_ ]?(?:invalid|expired|revoked|not[-_ ]?valid)|'
  r'(?:invalid|expired|revoked|incorrect|missing)[-_ ]?(?:api[-_ ]?key|credential|(?:access[-_ ]?)?token)|'
  r'(?:auth|authentication|authorization)[-_ ]?(?:error|failed|failure|required)|'
  r'unauthori[sz]ed|unauthenticated|not[-_ ]?authori[sz]ed|access[-_ ]?denied|permission[-_ ]?denied|forbidden|'
  r'鉴权失败|认证失败|无效的?密钥|权限不足',
  caseSensitive: false,
);

final RegExp _billingOrQuotaError = RegExp(
  r'(?:insufficient|exhausted|depleted)[-_ ]*(?:quota|balance|credits?|funds)|'
  r'quota[-_ ]*(?:exceeded|exhausted|depleted)|(?:exceeded|exhausted).{0,30}(?:current|usage|trial|daily|monthly|free) quota|'
  r'(?:free|trial|usage|daily|monthly|billing|budget|spend|set)[-_ ]*(?:tier|quota|limit).{0,24}(?:exhaust|exceed|reach|only)|'
  r'allocation[._-]?quota|freetieronly|accountoverdue|arrearage|out[_ ]of[_ ]service|payment[-_ ]?required|'
  r'billing[-_ ]?(?:not[-_ ]?enabled|hard[-_ ]?limit)|credit[-_ ]?balance[-_ ]?too[-_ ]?low|'
  r'check your plan and billing|out of credits|limit:\s*0\b|'
  r'余额不足|欠费|配额不足|配额已用完|额度不足|额度已用尽|达到.{0,8}用量上限',
  caseSensitive: false,
);

Object? _decodeErrorEnvelope(Object? data) {
  if (data is! String) return data;
  final String text = data.trimLeft();
  if (!text.startsWith('{') && !text.startsWith('[')) return data;
  try {
    return jsonDecode(text);
  } on FormatException {
    return data;
  }
}

String? _persistentRejectionMessage(Object? data) {
  final List<String> signals = _errorSignals(_decodeErrorEnvelope(data))
      .toList();
  if (signals.any(_authorizationError.hasMatch)) {
    return '服务拒绝访问（429），请检查 API Key 与权限。';
  }
  if (signals.any(_billingOrQuotaError.hasMatch)) {
    return '服务余额或配额不足（429），请检查账户用量与计费设置。';
  }
  return null;
}

Iterable<String> _errorSignals(Object? data) sync* {
  if (data is String) {
    yield data;
  } else if (data is List) {
    for (final Object? item in data) {
      yield* _errorSignals(item);
    }
  } else if (data is Map) {
    for (final String field in const <String>[
      'error',
      'errors',
      'output',
      'details',
      'violations',
      'innererror',
      'innerError',
      'inner_error',
      'code',
      'type',
      'status',
      'reason',
      'error_code',
      'error_type',
      'message',
      'error_description',
      'description',
    ]) {
      yield* _errorSignals(data[field]);
    }
    final Object? quotaId = data['quotaId'];
    if (quotaId is String && quotaId.toLowerCase().contains('perday')) {
      yield 'daily quota exceeded';
    }
  }
}

final RegExp _retryAfterSeconds = RegExp(r'^\d+$');

Duration? _retryAfter(Headers headers) {
  final List<String>? values = headers[HttpHeaders.retryAfterHeader];
  if (values == null || values.length != 1) return null;
  final String value = values.single.trim();
  if (_retryAfterSeconds.hasMatch(value)) {
    const int maxSeconds = 0x7fffffffffffffff ~/ Duration.microsecondsPerSecond;
    final int? seconds = int.tryParse(value);
    return Duration(
      seconds: seconds != null && seconds < maxSeconds ? seconds : maxSeconds,
    );
  }
  try {
    final Duration remaining = HttpDate.parse(value).difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  } on HttpException {
    return null;
  } on RangeError {
    return null;
  }
}

/// 下载结果图片为字节（限制 30MB）。
Future<Uint8List> downloadImageBytes(
  Dio dio,
  String url, {
  Map<String, String> headers = const <String, String>{},
  CancelToken? cancelToken,
}) async {
  cancelToken?.throwIfCancelled();
  final Uri? uri = Uri.tryParse(url);
  if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
    throw AdapterException('bad_url', '结果图片 URL 非法。', failureStage: 'download');
  }
  final Response<List<int>> resp;
  try {
    resp = await dio.get<List<int>>(
      url,
      cancelToken: cancelToken?.dioToken,
      options: Options(
        responseType: ResponseType.bytes,
        headers: headers,
        maxRedirects: 3,
        followRedirects: true,
      ),
    );
  } on DioException {
    cancelToken?.throwIfCancelled();
    rethrow;
  }
  cancelToken?.throwIfCancelled();
  final List<int>? bytes = resp.data;
  if (bytes == null || bytes.isEmpty) {
    throw mapEditResponseError(
      resp,
      'empty_image',
      '下载结果图片失败：内容为空。',
      failureStage: 'download',
    );
  }
  if (bytes.length > 30 * 1024 * 1024) {
    throw mapEditResponseError(
      resp,
      'too_large',
      '结果图片超过大小限制。',
      failureStage: 'download',
    );
  }
  return Uint8List.fromList(bytes);
}
