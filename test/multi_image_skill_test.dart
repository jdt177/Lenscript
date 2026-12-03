import 'package:flutter_test/flutter_test.dart';
import 'package:lenscript/app/draft_controller.dart';
import 'package:lenscript/core/media/image_import_service.dart';
import 'package:lenscript/core/models/enums.dart';
import 'package:lenscript/core/models/generation_job.dart';
import 'package:lenscript/core/models/skill.dart';

ImportedImage _image(String path) =>
    ImportedImage(path: path, width: 100, height: 100, bytes: 10, format: 'JPG');

Skill _skill({int minImages = 1, int maxImages = 1}) => Skill(
      id: 's',
      version: '1',
      title: 't',
      category: '创意',
      summary: 's',
      promptTemplate: 'p',
      minImages: minImages,
      maxImages: maxImages,
    );

GenerationJob _job({List<String> paths = const <String>[]}) => GenerationJob(
      jobId: 'j',
      createdAt: DateTime(2026, 12, 3),
      updatedAt: DateTime(2026, 12, 3),
      status: JobStatus.draft,
      sourceLocalPath: '/input/a.jpg',
      sourceLocalPaths: paths,
    );

void main() {
  test('技能可声明多图数量范围', () {
    final Skill one = _skill();
    final Skill two = _skill(minImages: 2, maxImages: 2);
    final Skill many = _skill(minImages: 2, maxImages: 9);
    expect(one.isMultiImage, isFalse);
    expect(one.imageCountLabel, '1 张');
    expect(two.isMultiImage, isTrue);
    expect(two.imageCountLabel, '2 张');
    expect(many.imageCountLabel, '2–9 张');
  });

  test('DraftController 支持多图并保留主图', () {
    final DraftController draft = DraftController();
    draft.setImages(<ImportedImage>[_image('/a.jpg'), _image('/b.jpg')]);
    expect(draft.imageCount, 2);
    expect(draft.image!.path, '/a.jpg');
    expect(draft.images[1].path, '/b.jpg');
    draft.addImages(<ImportedImage>[_image('/c.jpg')]);
    expect(draft.imageCount, 3);
  });

  test('GenerationJob 单图任务回退到 sourceLocalPath，多图任务返回全部', () {
    expect(_job().inputImagePaths, <String>['/input/a.jpg']);
    expect(
      _job(paths: <String>['/a.jpg', '/b.jpg']).inputImagePaths,
      <String>['/a.jpg', '/b.jpg'],
    );
  });
}
