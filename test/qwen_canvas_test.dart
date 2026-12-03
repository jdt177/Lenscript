import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart' hide CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lenscript/core/models/enums.dart';
import 'package:lenscript/core/models/provider_profile.dart';
import 'package:lenscript/core/providers/dashscope_qwen_image_adapter.dart';
import 'package:lenscript/core/providers/image_edit_adapter.dart';
import 'package:lenscript/core/services/prompt_guard.dart';

void main() {
  test('只有明确的画幅要求覆盖原图比例', () {
    expect(PromptGuard.selectCanvas('不要生成拼贴', null), isNull);
    expect(PromptGuard.selectCanvas('画幅：3:4', null), '3:4');
    expect(PromptGuard.selectCanvas('两部分高度比例 1:1', '3:4'), '3:4');
    expect(PromptGuard.harden('自然调色，不要生成拼贴'), contains('保持原图的宽高比'));
    expect(PromptGuard.harden('上下两区各占一半', canvasAspectRatio: '3:4'),
        contains('输出画布宽高比为 3:4'));
  });

  test('千问对普通调色、海报和 EXIF 旋转分别发送正确画幅', () async {
    final Directory folder = await Directory.systemTemp.createTemp('lenscript_canvas_');
    addTearDown(() => folder.delete(recursive: true));
    final img.Image landscape = img.Image(width: 160, height: 90);
    final File input = await File('${folder.path}/land.png').writeAsBytes(img.encodePng(landscape));
    landscape.exif.imageIfd.orientation = 6;
    final File portrait = await File('${folder.path}/rotated.jpg').writeAsBytes(img.encodeJpg(landscape));
    final List<Object?> sizes = <Object?>[];
    final Dio dio = Dio();
    addTearDown(dio.close);
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      if (options.method == 'POST') {
        sizes.add((options.data as Map)['parameters']['size']);
        handler.resolve(Response<dynamic>(requestOptions: options, statusCode: 200, data: {
          'output': {'choices': [{'message': {'content': [{'image': 'https://cdn.example.test/image.png'}]}}]},
        }));
      } else {
        handler.resolve(Response<List<int>>(requestOptions: options, statusCode: 200,
            data: Uint8List.fromList(<int>[1])));
      }
    }));
    final adapter = DashScopeQwenImageAdapter(resolveCredential: (_) async => 'test-only', dio: dio);
    const profile = ProviderProfile(
      id: 'test', displayName: '千问', protocolType: ProtocolType.dashscopeQwenEdit,
      modelId: 'qwen-image-3.0-pro', baseUrl: 'https://example.test',
    );
    Future<void> request(File file, [String? canvas]) async {
      await adapter.editImage(EditRequest(
        jobId: 'test', inputImagePath: file.path, modelId: profile.modelId,
        resolvedPrompt: PromptGuard.harden('保持风景，不要生成拼贴', canvasAspectRatio: canvas),
        supportedOptions: {PromptGuard.canvasOption: ?canvas},
      ), profile: profile, cancelToken: CancelToken());
    }
    await request(input);
    await request(input, '3:4');
    await request(input, '3:5');
    await request(input, PromptGuard.autoCanvas);
    await request(portrait);
    expect(sizes, <Object?>['1536*864', '1152*1536', '921*1535', null, '864*1536']);
  });
}
