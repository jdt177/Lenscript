import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart' hide CancelToken;
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../models/provider_profile.dart';
import '../services/prompt_guard.dart';
import 'adapter_utils.dart';
import 'image_edit_adapter.dart';

/// 阿里云百炼 · Qwen-Image-Edit 适配器（qwen-image-3.0-pro / qwen-image-2.x 等）。
/// 使用 DashScope 多模态生成同步接口：
///   POST {base}/api/v1/services/aigc/multimodal-generation/generation
/// 输入图片以 base64 data URI 放入 messages[].content[].image，
/// 返回 output.choices[0].message.content[].image（图片 URL），再下载为字节。
class DashScopeQwenImageAdapter implements ImageEditAdapter {
  DashScopeQwenImageAdapter({required this.resolveCredential, Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 30),
              // Qwen-Image 同步生成本身较慢，给足 5 分钟，避免长任务被客户端提前掐断。
              receiveTimeout: const Duration(seconds: 300),
              sendTimeout: const Duration(seconds: 300),
              validateStatus: (int? s) => s != null && s >= 200 && s < 300,
            ));

  final CredentialResolver resolveCredential;
  final Dio _dio;

  @override
  String get protocolId => 'dashscope_qwen_edit';

  String _base(ProviderProfile p) {
    final String b = stripTrailingSlash(p.baseUrl);
    return b.isEmpty ? 'https://dashscope.aliyuncs.com' : b;
  }

  String _model(ProviderProfile p) {
    final String m = p.modelId.trim();
    return m.isEmpty ? 'qwen-image-3.0-pro' : m;
  }

  String? _computeSize(EditRequest request, Uint8List inputBytes) {
    final Object? raw = request.supportedOptions['size'];
    if (raw is String && raw.trim().isNotEmpty) {
      return raw.trim().toLowerCase().replaceAll('x', '*');
    }
    final String model = request.modelId.trim().toLowerCase();
    if (model.isNotEmpty && !RegExp(r'^qwen-image-(?:3\.0|2\.[01])(?:-|$)').hasMatch(model)) {
      return null;
    }
    final String? canvas = request.supportedOptions[PromptGuard.canvasOption] as String?;
    if (canvas == PromptGuard.autoCanvas) return null;
    final ratio = PromptGuard.parseRatio(canvas) ?? _inputDimensions(inputBytes);
    if (ratio == null || ratio.width <= 0 || ratio.height <= 0) return null;

    final int shorter = ratio.width < ratio.height ? ratio.width : ratio.height;
    final int longer = ratio.width > ratio.height ? ratio.width : ratio.height;
    if (longer > shorter * 8) return null;
    final int divisor = ratio.width.gcd(ratio.height);
    final int units = longer ~/ divisor;
    final int scale = (1536 / units).round();
    final int exactWidth = ratio.width ~/ divisor * scale;
    final int exactHeight = ratio.height ~/ divisor * scale;
    if (scale * units <= 2048 && exactWidth * exactHeight >= 512 * 512) {
      return '$exactWidth*$exactHeight';
    }
    return '${(1536 * ratio.width / longer).round()}*${(1536 * ratio.height / longer).round()}';
  }

  ({int width, int height})? _inputDimensions(Uint8List bytes) {
    final img.DecodeInfo? info = img.findDecoderForData(bytes)?.startDecode(bytes);
    if (info == null) return null;
    if (info is img.JpegInfo) {
      final int? orientation = img.decodeJpgExif(bytes)?.imageIfd.orientation;
      if (orientation != null && orientation >= 5 && orientation <= 8) {
        return (width: info.height, height: info.width);
      }
    }
    return (width: info.width, height: info.height);
  }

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
        message: mapDioError(e, notFoundHint: '接口不可用（404）：请检查 Base URL（默认 https://dashscope.aliyuncs.com）。'),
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
    if (cancelToken.isCancelled) {
      throw AdapterException('cancelled', '任务已取消。');
    }
    final Uint8List inputBytes = await File(request.inputImagePath).readAsBytes();
    final String dataUri =
        'data:${mimeOfPath(request.inputImagePath)};base64,${base64Encode(inputBytes)}';
    final String? size = _computeSize(request, inputBytes);
    final Map<String, dynamic> parameters = <String, dynamic>{
      'n': 1,
      'watermark': false,
      // 关闭内置提示词扩写：技能提示本身已足够详细，扩写只会额外增加一次大模型耗时。
      'prompt_extend': false,
      if ((request.negativePrompt ?? '').trim().isNotEmpty)
        'negative_prompt': request.negativePrompt,
    };
    if (size != null) parameters['size'] = size;
    final Map<String, dynamic> body = <String, dynamic>{
      'model': _model(profile),
      'input': <String, dynamic>{
        'messages': <dynamic>[
          <String, dynamic>{
            'role': 'user',
            'content': <dynamic>[
              <String, dynamic>{'image': dataUri},
              <String, dynamic>{'text': request.resolvedPrompt},
            ],
          },
        ],
      },
      'parameters': parameters,
    };
    await cancelToken.waitForSubmission();
    final Stopwatch sw = Stopwatch()..start();
    bool downloading = false;
    debugPrint(
        '[Qwen] → POST model=${_model(profile)} size=${size ?? 'null'} '
        'bytes=${inputBytes.length} promptExtend=false');
    try {
      final Response<dynamic> resp = await _dio.post<dynamic>(
        '${_base(profile)}/api/v1/services/aigc/multimodal-generation/generation',
        data: body,
        cancelToken: cancelToken.dioToken,
        options: Options(headers: <String, String>{'Authorization': 'Bearer $key'}),
      );
      sw.stop();
      debugPrint('[Qwen] ← HTTP ${resp.statusCode} in ${sw.elapsedMilliseconds}ms');
      if (cancelToken.isCancelled) {
        throw AdapterException('cancelled', '任务已取消（远程可能已受理并计费）。');
      }
      downloading = true;
      sw
        ..reset()
        ..start();
      return await parseGeneratedImage(resp, (data) => _parseResponse(data, cancelToken));
    } on DioException catch (e) {
      cancelToken.throwIfCancelled();
      sw.stop();
      final bool isTimeout = e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.transformTimeout;
      debugPrint(
          '[Qwen] ✖ ${e.type} status=${e.response?.statusCode} '
          'after ${sw.elapsedMilliseconds}ms');
      if (isTimeout) {
        final String stage = downloading
            ? '下载成图'
            : switch (e.type) {
                DioExceptionType.connectionTimeout => '连接服务',
                DioExceptionType.sendTimeout => '上传照片',
                _ => '等待服务生成',
              };
        final int seconds = (sw.elapsedMilliseconds / 1000).round();
        throw mapEditRequestError(
          e,
          failureStage: downloading ? 'download' : 'submission',
          code: 'timeout',
          message: '$stage超时（已等待 $seconds 秒）。',
        );
      }
      throw mapEditRequestError(
        e,
        failureStage: downloading ? 'download' : 'submission',
        code: downloading ? 'result_download' : null,
        message: downloading ? '服务已返回结果，但成图下载失败。' : mapDioError(e,
            notFoundHint: '接口不存在（404）：请检查 Base URL 与模型 ID。'),
      );
    }
  }

  Future<EditResult> _parseResponse(dynamic data, CancelToken cancelToken) async {
    if (data is! Map) {
      throw AdapterException('bad_response', '响应格式错误：不是 JSON 对象。');
    }
    final dynamic output = data['output'];
    if (output is Map) {
      final dynamic choices = output['choices'];
      if (choices is List && choices.isNotEmpty) {
        final dynamic first = choices.first;
        if (first is Map) {
          final dynamic message = first['message'];
          if (message is Map) {
            final dynamic content = message['content'];
            if (content is List) {
              for (final dynamic item in content) {
                if (item is Map) {
                  final String? url = item['image'] as String?;
                  if (url != null && url.isNotEmpty) {
                    final Uint8List bytes = await downloadImageBytes(_dio, url, cancelToken: cancelToken);
                    return EditResult(bytes: bytes, mimeType: 'image/png');
                  }
                }
              }
            }
          }
        }
      }
    }
    throw AdapterException('no_image', '响应中未包含图片结果。');
  }
}
