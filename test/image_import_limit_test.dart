import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lenscript/core/media/image_import_service.dart';

void main() {
  test('批量选择将上限交给系统相册，取消时返回空列表', () async {
    final _GalleryPicker picker = _GalleryPicker(const <XFile>[]);
    final ImageImportService service = ImageImportService(picker: picker);

    expect(await service.pickMultipleFromGallery(limit: 10), isEmpty);
    expect(picker.receivedLimit, 10);
  });

  test('系统相册忽略上限并返回 11 张时，在复制任何文件前拒绝', () async {
    final _GalleryPicker picker = _GalleryPicker(
      List<XFile>.generate(11, (index) => XFile('photo-$index.jpg')),
    );
    final ImageImportService service = ImageImportService(picker: picker);

    await expectLater(
      service.pickMultipleFromGallery(limit: 10),
      throwsA(isA<FormatException>().having((error) => error.message, '提示', contains('10 张'))),
    );
  });
}

class _GalleryPicker extends ImagePicker {
  _GalleryPicker(this.images);

  final List<XFile> images;
  int? receivedLimit;

  @override
  Future<List<XFile>> pickMultiImage({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    int? limit,
    bool requestFullMetadata = true,
  }) async {
    receivedLimit = limit;
    return images;
  }
}
