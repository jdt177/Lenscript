import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart' hide CancelToken;

import '../models/provider_profile.dart';
import 'adapter_utils.dart';
import 'image_edit_adapter.dart';

/// Google Gemini 图像适配器（generateContent 多模态）。
/// 适用于 gemini-2.5-flash-image（俗称 nano banana）等支持图像输出的模型。
/// 图片以 base64 inline_data 提交，返回 inlineData 也以 base64 取回。
class GeminiImageAdapter implements ImageEditAdapter {
  GeminiImageAdapter({required this.resolveCredential, Dio? dio})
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
  String get protocolId => 'google_gemini';

  String _base(ProviderProfile p) {
    final String b = stripTrailingSlash(p.baseUrl);
    return b.isEmpty ? 'https://generativelanguage.googleapis.com' : b;
  }

  String _model(ProviderProfile p) {
    final String m = p.modelId.trim();
    return m.isEmpty ? 'gemini-2.5-flash-image' : m;
  }

  Map<String, String> _headers(String key) => <String, String>{
        'x-goog-api-key': key,
      };

  @override
  Future<ConnectionTestResult> checkConnection(ProviderProfile profile) async {
    if (profile.baseUrl.trim().isEmpty && profile.modelId.trim().isEmpty) {
      return const ConnectionTestResult(ok: false, message: '请填写 Base URL 与模型 ID。');
    }
    final String? key = await resolveCredential(profile.credentialId);
    if (key == null || key.isEmpty) {
      return const ConnectionTestResult(ok: false, message: '未找到 API Key，请先保存凭证。');
    }
    try {
      final Response<dynamic> resp = await _dio.get<dynamic>(
        '${_base(profile)}/v1beta/models',
        options: Options(headers: _headers(key)),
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
        message: mapDioError(e),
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
    final Map<String, dynamic> body = <String, dynamic>{
      'contents': <dynamic>[
        <String, dynamic>{
          'role': 'user',
          'parts': <dynamic>[
            <String, dynamic>{'text': request.resolvedPrompt},
            <String, dynamic>{
              'inline_data': <String, dynamic>{
                'mime_type': mimeOfPath(request.inputImagePath),
                'data': base64Encode(inputBytes),
              },
            },
          ],
        },
      ],
      'generationConfig': <String, dynamic>{
        'responseModalities': <String>['TEXT', 'IMAGE'],
      },
    };
    await cancelToken.waitForSubmission();
    final Response<dynamic> resp;
    try {
      resp = await _dio.post<dynamic>(
        '${_base(profile)}/v1beta/models/${_model(profile)}:generateContent',
        data: body,
        cancelToken: cancelToken.dioToken,
        options: Options(headers: _headers(key)),
      );
    } on DioException catch (e) {
      cancelToken.throwIfCancelled();
      throw mapEditRequestError(e, failureStage: 'submission');
    }
    cancelToken.throwIfCancelled();
    return parseGeneratedImage(resp, _parseResponse);
  }

  EditResult _parseResponse(dynamic data) {
    if (data is! Map) {
      throw AdapterException('bad_response', '响应格式错误：不是 JSON 对象。');
    }
    final List<dynamic>? candidates = data['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw AdapterException('empty_result', '模型未返回候选结果。');
    }
    final Map<dynamic, dynamic> candidate = candidates.first as Map<dynamic, dynamic>;
    final dynamic contentRaw = candidate['content'];
    if (contentRaw is Map) {
      final List<dynamic>? parts = contentRaw['parts'] as List<dynamic>?;
      if (parts != null) {
        for (final dynamic part in parts) {
          if (part is Map) {
            final dynamic inline = part['inlineData'] ?? part['inline_data'];
            if (inline is Map) {
              final String? b64 = inline['data'] as String?;
              final String? mime =
                  (inline['mimeType'] ?? inline['mime_type']) as String?;
              if (b64 != null && b64.isNotEmpty) {
                final Uint8List bytes = base64Decode(b64);
                if (bytes.isNotEmpty) {
                  return EditResult(bytes: bytes, mimeType: mime ?? 'image/png');
                }
              }
            }
          }
        }
      }
    }
    throw AdapterException('no_image', '响应中未包含图片数据。');
  }
}
