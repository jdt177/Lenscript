import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart' hide CancelToken;
import 'package:flutter_test/flutter_test.dart';

import 'package:lenscript/core/models/enums.dart';
import 'package:lenscript/core/models/provider_profile.dart';
import 'package:lenscript/core/providers/image_edit_adapter.dart';
import 'package:lenscript/core/providers/openai_image_adapter.dart';

const ProviderProfile _profile = ProviderProfile(
  id: 'test',
  displayName: 'Test',
  protocolType: ProtocolType.openaiImages,
  modelId: 'test-model',
  baseUrl: 'https://provider.example.test/v1',
  credentialId: 'test-credential',
);
const String _key = 'test-only-token';
const List<int> _jpeg = <int>[0xff, 0xd8, 0xff, 0xe0, 0, 0, 0xff, 0xd9];

class _Transport implements HttpClientAdapter {
  _Transport(this.respond);

  final ResponseBody Function(RequestOptions) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await requestStream?.drain<void>();
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _resultUrl(String url) => ResponseBody.fromString(
  jsonEncode(<String, Object>{'data': <Object>[<String, String>{'url': url}]}),
  200,
  headers: <String, List<String>>{Headers.contentTypeHeader: <String>['application/json']},
);

void main() {
  late Directory temp;
  late EditRequest request;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('lenscript_openai_test_');
    final File file = await File('${temp.path}/source.png').writeAsBytes(_jpeg);
    request = EditRequest(
      jobId: 'test-job',
      inputImagePath: file.path,
      resolvedPrompt: 'test prompt',
      modelId: _profile.modelId,
    );
  });

  tearDown(() async {
    await temp.delete(recursive: true);
  });

  test('JPEG 使用真实文件类型，跨域下载和重定向均无 API Key', () async {
    final CancelToken token = CancelToken();
    final Dio api = Dio()..httpClientAdapter = _Transport((options) {
      expect(options.uri.toString(), 'https://provider.example.test/v1/images/edits');
      expect(options.headers[HttpHeaders.authorizationHeader], 'Bearer $_key');
      expect(options.followRedirects, isFalse);
      expect(options.cancelToken, same(token.dioToken));
      final FormData form = options.data as FormData;
      final MultipartFile image = form.files.single.value;
      expect(image.filename, 'input.jpg');
      expect(image.contentType?.mimeType, 'image/jpeg');
      return _resultUrl('https://cdn.example.test/redirect');
    });
    final List<Uri> downloads = <Uri>[];
    final Dio download = Dio()..httpClientAdapter = _Transport((options) {
      downloads.add(options.uri);
      expect(options.headers.keys.map((header) => header.toLowerCase()),
          isNot(contains(HttpHeaders.authorizationHeader)));
      expect(options.followRedirects, isFalse);
      expect(options.cancelToken, same(token.dioToken));
      if (downloads.length == 1) {
        return ResponseBody.fromBytes(<int>[], 302, headers: <String, List<String>>{
          HttpHeaders.locationHeader: <String>['https://assets.example.test/photo?sig=123'],
        });
      }
      return ResponseBody.fromBytes(_jpeg, 200);
    });
    final OpenAiImageEditAdapter adapter = OpenAiImageEditAdapter(
      resolveCredential: (_) async => _key,
      dio: api,
      downloadDio: download,
    );

    final EditResult result = await adapter.editImage(request, profile: _profile, cancelToken: token);
    expect(downloads.map((uri) => uri.toString()), <String>[
      'https://cdn.example.test/redirect',
      'https://assets.example.test/photo?sig=123',
    ]);
    expect(result.bytes, _jpeg);
    expect(result.mimeType, 'image/jpeg');
  });

  test('未知协议或嵌入凭证的结果 URL 在请求前被拒绝', () async {
    for (final String url in <String>[
      'file:///image.jpg',
      'https://demo@cdn.example.test/image.jpg',
      'https:/image.jpg',
    ]) {
      final OpenAiImageEditAdapter adapter = OpenAiImageEditAdapter(
        resolveCredential: (_) async => _key,
        dio: Dio()..httpClientAdapter = _Transport((_) => _resultUrl(url)),
        downloadDio: Dio()..httpClientAdapter = _Transport((_) => throw StateError('不应请求下载')),
      );
      await expectLater(
        adapter.editImage(request, profile: _profile, cancelToken: CancelToken()),
        throwsA(isA<AdapterException>().having((error) => error.code, 'code', 'bad_url')),
      );
    }
  });
}
