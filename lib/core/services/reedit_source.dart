import '../models/generation_job.dart';

/// 找到「重新编辑」应使用的原始输入任务。
///
/// 生成结果不能作为下一次生成的输入；如果这张结果本身来自一次重新编辑，
/// 就沿 parentJobId 一直回溯到最初的那张原图。
Future<GenerationJob> resolveReeditSource(
  GenerationJob job, {
  required Future<GenerationJob?> Function(String jobId) load,
}) async {
  GenerationJob root = job;
  final Set<String> visited = <String>{job.jobId};
  while (root.parentJobId != null && visited.add(root.parentJobId!)) {
    final GenerationJob? parent = await load(root.parentJobId!);
    if (parent == null || parent.sourceLocalPath.isEmpty) break;
    root = parent;
  }
  return root;
}
