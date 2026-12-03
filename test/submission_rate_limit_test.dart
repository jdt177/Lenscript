import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart' hide CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:lenscript/core/models/enums.dart';
import 'package:lenscript/core/models/provider_profile.dart';
import 'package:lenscript/core/providers/azure_openai_image_adapter.dart';
import 'package:lenscript/core/providers/dashscope_image_adapter.dart';
import 'package:lenscript/core/providers/dashscope_qwen_image_adapter.dart';
import 'package:lenscript/core/providers/gemini_image_adapter.dart';
import 'package:lenscript/core/providers/image_edit_adapter.dart';
import 'package:lenscript/core/providers/openai_image_adapter.dart';
import 'package:lenscript/core/providers/volcengine_image_adapter.dart';

const String _key = 'test-only-key';
const String _imageUrl = 'https://cdn.example.test/generated.png';
const String _providerUrl = 'https://provider.example.test';

Future<String?> _resolveCredential(String? _) async => _key;

class _Transport implements HttpClientAdapter {
  _Transport(this.respond);

  final ResponseBody Function(RequestOptions) respond;
  final List<String> methods = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await requestStream?.drain<void>();
    methods.add(options.method);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ImageEditAdapter _adapter(ProtocolType protocol, Dio dio) => switch (protocol) {
  ProtocolType.openaiImages => OpenAiImageEditAdapter(
    resolveCredential: _resolveCredential,
    dio: dio,
    downloadDio: dio,
  ),
  ProtocolType.azureOpenai => AzureOpenAiImageAdapter(
    resolveCredential: _resolveCredential,
    dio: dio,
  ),
  ProtocolType.dashscopeWanx => DashScopeWanxAdapter(
    resolveCredential: _resolveCredential,
    dio: dio,
  ),
  ProtocolType.dashscopeQwenEdit => DashScopeQwenImageAdapter(
    resolveCredential: _resolveCredential,
    dio: dio,
  ),
  ProtocolType.googleGemini => GeminiImageAdapter(
    resolveCredential: _resolveCredential,
    dio: dio,
  ),
  ProtocolType.volcengineSeedream => VolcengineSeedreamAdapter(
    resolveCredential: _resolveCredential,
    dio: dio,
  ),
  _ => throw ArgumentError.value(protocol),
};

ResponseBody _json(
  int status,
  Object data, {
  String? retryAfter,
  Map<String, List<String>> headers = const {},
}) => ResponseBody.fromString(
  jsonEncode(data),
  status,
  headers: <String, List<String>>{
    Headers.contentTypeHeader: <String>['application/json'],
    if (retryAfter != null) 'Retry-After': <String>[retryAfter],
    ...headers,
  },
);

TypeMatcher<AdapterException> _failure({
  required int? status,
  required bool retryable,
  String? code,
  required String stage,
}) => isA<AdapterException>()
    .having((error) => error.httpStatus, 'HTTP status', status)
    .having((error) => error.failureStage, 'failure stage', stage)
    .having(
      (error) => error.retryableSubmission,
      'retryable submission',
      retryable,
    )
    .having(
      (error) => error.code,
      'code',
      status == 429 ? 'rate_limited' : code,
    )
    .having(
      (error) => error.toString(),
      'sanitized log',
      isNot(contains(_key)),
    );

void main() {
  const List<ProtocolType> remoteProtocols = <ProtocolType>[
    ProtocolType.openaiImages,
    ProtocolType.azureOpenai,
    ProtocolType.dashscopeWanx,
    ProtocolType.dashscopeQwenEdit,
    ProtocolType.googleGemini,
    ProtocolType.volcengineSeedream,
  ];
  late Directory temp;
  late EditRequest request;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('lenscript_submission_test_');
    final File source = await File('${temp.path}/input.png')
        .writeAsBytes(<int>[0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
    request = EditRequest(
      jobId: 'test-job',
      inputImagePath: source.path,
      resolvedPrompt: 'test prompt',
      modelId: 'test-model',
    );
  });

  tearDown(() => temp.delete(recursive: true));

  Future<EditResult> edit(
    ProtocolType protocol,
    _Transport transport, {
    CancelToken? cancelToken,
  }) {
    final Dio dio = Dio()..httpClientAdapter = transport;
    addTearDown(dio.close);
    return _adapter(protocol, dio).editImage(
      request,
      profile: ProviderProfile(
        id: 'test',
        displayName: 'Test',
        protocolType: protocol,
        modelId: request.modelId,
        baseUrl: _providerUrl,
        credentialId: 'test-credential',
      ),
      cancelToken: cancelToken ?? CancelToken(),
    );
  }

  for (final ProtocolType protocol in remoteProtocols) {
    test('${protocol.id} 首次提交 429 可重提，遵守秒数 Retry-After', () async {
      final _Transport transport = _Transport(
        (_) => _json(429, <String, Object>{
          'code': 'Throttling.RateQuota',
          'message': 'Requests per minute limit exceeded',
        }, retryAfter: '7'),
      );
      final Completer<void> preparing = Completer<void>();
      final Completer<void> permit = Completer<void>();
      final CancelToken cancelToken = CancelToken(
        beforeSubmission: () {
          preparing.complete();
          return permit.future;
        },
      );
      final Future<void> result = expectLater(
        edit(protocol, transport, cancelToken: cancelToken),
        throwsA(
          _failure(status: 429, retryable: true, stage: 'submission').having(
            (error) => error.retryAfter,
            'Retry-After',
            const Duration(seconds: 7),
          ),
        ),
      );
      await preparing.future;
      expect(transport.methods, isEmpty);
      permit.complete();
      await result;
      expect(transport.methods, <String>['POST']);
    });
  }

  test('HTTP 日期、已过期日期和无效 Retry-After', () async {
    final DateTime future = DateTime.now().add(const Duration(minutes: 1));
    final Map<String, Matcher> headers = <String, Matcher>{
      HttpDate.format(future): isA<Duration>().having(
        (delay) => delay.inMilliseconds,
        'milliseconds',
        inInclusiveRange(55000, 60000),
      ),
      HttpDate.format(DateTime.utc(2020)): equals(Duration.zero),
      'invalid': isNull,
      '-4': isNull,
    };
    for (final MapEntry<String, Matcher> entry in headers.entries) {
      final _Transport transport = _Transport(
        (_) => _json(429, <String, Object>{}, retryAfter: entry.key),
      );
      await expectLater(
        edit(ProtocolType.openaiImages, transport),
        throwsA(
          _failure(
            status: 429,
            retryable: true,
            stage: 'submission',
          ).having((error) => error.retryAfter, 'Retry-After', entry.value),
        ),
      );
    }
  });

  test('服务商特有的余额、配额和鉴权 429 不自动重提，也不暴露原始错误', () async {
    final List<(ProtocolType, Object, String)> errors =
        <(ProtocolType, Object, String)>[
          (
            ProtocolType.openaiImages,
            {
              'error': {'type': 'insufficient_quota', 'message': _key},
            },
            '余额或配额',
          ),
          (
            ProtocolType.azureOpenai,
            {
              'error': {
                'innererror': {'code': 'invalid_api_key'},
                'message': _key,
              },
            },
            'API Key',
          ),
          (
            ProtocolType.dashscopeWanx,
            {'code': 'AllocationQuota.FreeTierOnly', 'message': _key},
            '余额或配额',
          ),
          (
            ProtocolType.dashscopeQwenEdit,
            {'code': 'Arrearage', 'message': _key},
            '余额或配额',
          ),
          (
            ProtocolType.googleGemini,
            {
              'error': {
                'status': 'RESOURCE_EXHAUSTED',
                'details': [
                  {
                    'violations': [
                      {'quotaId': 'GenerateRequestsPerDayPerProjectPerModel'},
                    ],
                  },
                ],
                'message': _key,
              },
            },
            '余额或配额',
          ),
          (
            ProtocolType.volcengineSeedream,
            {
              'error': {'code': 'QuotaExceeded', 'message': _key},
            },
            '余额或配额',
          ),
        ];
    for (final (ProtocolType protocol, Object data, String hint) in errors) {
      final _Transport transport = _Transport(
        (_) => _json(429, data, retryAfter: '10'),
      );
      await expectLater(
        edit(protocol, transport),
        throwsA(
          _failure(status: 429, retryable: false, stage: 'submission')
              .having((error) => error.retryAfter, 'Retry-After', isNull)
              .having(
                (error) => error.message,
                'localized cause',
                contains(hint),
              ),
        ),
      );
    }
  });

  final Map<ProtocolType, Object> downloadResults = <ProtocolType, Object>{
    for (final ProtocolType protocol in <ProtocolType>[
      ProtocolType.openaiImages,
      ProtocolType.azureOpenai,
      ProtocolType.volcengineSeedream,
    ])
      protocol: {
        'data': [
          {'url': _imageUrl},
        ],
      },
    ProtocolType.dashscopeWanx: {
      'output': {
        'results': [
          {'url': _imageUrl},
        ],
      },
    },
    ProtocolType.dashscopeQwenEdit: {
      'output': {
        'choices': [
          {
            'message': {
              'content': [
                {'image': _imageUrl},
              ],
            },
          },
        ],
      },
    },
  };
  for (final MapEntry<ProtocolType, Object> entry in downloadResults.entries) {
    test('${entry.key.id} 成图下载 429 不自动重提', () async {
      final _Transport transport = _Transport((options) {
        if (options.method == 'POST') return _json(200, entry.value);
        expect(options.uri.toString(), _imageUrl);
        return _json(
          429,
          <String, Object>{},
          retryAfter: '10',
          headers: {
            'x-request-id': ['download-trace'],
          },
        );
      });
      await expectLater(
        edit(entry.key, transport),
        throwsA(
          _failure(status: 429, retryable: false, stage: 'download')
              .having((error) => error.retryAfter, 'Retry-After', isNull)
              .having(
                (error) => error.requestId,
                'download trace',
                'download-trace',
              ),
        ),
      );
      expect(transport.methods, <String>['POST', 'GET']);
    });
  }

  test('万相任务受理后轮询 429 不自动重提', () async {
    final _Transport transport = _Transport((options) {
      if (options.method == 'POST') {
        return _json(200, {
          'output': {'task_id': 'accepted-job'},
        });
      }
      expect(options.uri.path, '/api/v1/tasks/accepted-job');
      return _json(
        429,
        <String, Object>{},
        retryAfter: '10',
        headers: {
          'x-dashscope-request-id': ['poll-trace'],
        },
      );
    });
    await expectLater(
      edit(ProtocolType.dashscopeWanx, transport),
      throwsA(
        _failure(status: 429, retryable: false, stage: 'generation')
            .having((error) => error.retryAfter, 'Retry-After', isNull)
            .having((error) => error.requestId, 'poll trace', 'poll-trace'),
      ),
    );
    expect(transport.methods, <String>['POST', 'GET']);
  });

  test('远端失败只保留独立请求 ID，HTTP 成功且任务失败时优先使用响应体 ID', () async {
    final _Transport rejected = _Transport(
      (_) => _json(
        429,
        {
          'error': {'request_id': _key},
        },
        headers: {
          'x-ms-request-id': [_key],
          'x-request-id': ['Bearer $_key'],
        },
      ),
    );
    await expectLater(
      edit(ProtocolType.azureOpenai, rejected),
      throwsA(
        _failure(status: 429, retryable: true, stage: 'submission').having(
          (error) => error.requestId,
          'credentials rejected as ID',
          isNull,
        ),
      ),
    );
    final _Transport failed = _Transport(
      (_) => _json(
        200,
        {
          'request_id': 'body-trace',
          'message': _key,
          'code': 'InvalidParameter',
        },
        headers: {
          'x-dashscope-request-id': ['header-trace'],
        },
      ),
    );
    await expectLater(
      edit(ProtocolType.dashscopeWanx, failed),
      throwsA(
        _failure(
          status: 200,
          retryable: false,
          code: 'submit_failed',
          stage: 'submission',
        ).having((error) => error.requestId, 'body trace', 'body-trace'),
      ),
    );
  });

  test('提交 5xx、连接超时或等待响应超时不自动重提', () async {
    final _Transport unavailable = _Transport(
      (_) => _json(503, <String, Object>{}, retryAfter: '3'),
    );
    await expectLater(
      edit(ProtocolType.openaiImages, unavailable),
      throwsA(
        _failure(
          status: 503,
          retryable: false,
          code: 'server_error',
          stage: 'submission',
        ).having((error) => error.retryAfter, 'Retry-After', isNull),
      ),
    );
    for (final DioExceptionType type in <DioExceptionType>[
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.badCertificate,
    ]) {
      final _Transport timeout = _Transport(
        (options) => throw DioException(requestOptions: options, type: type),
      );
      await expectLater(
        edit(ProtocolType.openaiImages, timeout),
        throwsA(
          _failure(
            status: null,
            retryable: false,
            code: type == DioExceptionType.badCertificate ? 'tls' : 'timeout',
            stage: type == DioExceptionType.receiveTimeout
                ? 'generation'
                : 'submission',
          ).having((error) => error.retryAfter, 'Retry-After', isNull),
        ),
      );
    }
  });
}
