import 'package:flutter_test/flutter_test.dart';
import 'package:lenscript/core/models/enums.dart';
import 'package:lenscript/core/models/generation_job.dart';
import 'package:lenscript/core/services/reedit_source.dart';

GenerationJob _job(
  String id,
  String source, {
  String? parent,
}) {
  final DateTime t = DateTime(2026, 12, 3);
  return GenerationJob(
    jobId: id,
    createdAt: t,
    updatedAt: t,
    status: JobStatus.succeeded,
    sourceLocalPath: source,
    parentJobId: parent,
  );
}

void main() {
  test('重新编辑沿 parentJobId 追溯到最初的原图', () async {
    final Map<String, GenerationJob> jobs = <String, GenerationJob>{
      'a': _job('a', '/input/original.jpg'),
      'b': _job('b', '/output/result_b.png', parent: 'a'),
      'c': _job('c', '/output/result_c.png', parent: 'b'),
    };
    final GenerationJob root = await resolveReeditSource(
      jobs['c']!,
      load: (String id) async => jobs[id],
    );
    expect(root.jobId, 'a');
    expect(root.sourceLocalPath, '/input/original.jpg');
  });

  test('没有父任务时使用自身原图', () async {
    final GenerationJob job = _job('single', '/input/single.jpg');
    final GenerationJob root = await resolveReeditSource(
      job,
      load: (String id) async => null,
    );
    expect(root.jobId, 'single');
  });

  test('父记录缺失或成环时不会卡死', () async {
    final Map<String, GenerationJob> jobs = <String, GenerationJob>{
      'a': _job('a', '/input/a.jpg', parent: 'b'),
      'b': _job('b', '/output/b.png', parent: 'a'),
    };
    final GenerationJob root = await resolveReeditSource(
      jobs['b']!,
      load: (String id) async => jobs[id],
    );
    expect(root.jobId, 'a');
  });
}
