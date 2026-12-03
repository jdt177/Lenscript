import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/models/enums.dart';
import '../../core/models/generation_job.dart';
import '../../core/widgets/empty_state.dart';
import 'generation_failure_details.dart';

class GenerationFailurePage extends StatefulWidget {
  const GenerationFailurePage({super.key, required this.jobId, this.snapshot});

  final String jobId;
  final GenerationJob? snapshot;

  @override
  State<GenerationFailurePage> createState() => _GenerationFailurePageState();
}

class _GenerationFailurePageState extends State<GenerationFailurePage> {
  Future<GenerationJob?>? _record;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.snapshot == null && _record == null) _load();
  }

  void _load() {
    _record = AppScope.of(context).historyRepo.getById(widget.jobId);
  }

  @override
  Widget build(BuildContext context) {
    final GenerationJob? snapshot = widget.snapshot;
    if (snapshot != null) return _buildPage(snapshot);
    return FutureBuilder<GenerationJob?>(
      future: _record,
      builder: (context, state) {
        if (state.connectionState != ConnectionState.done) {
          return Scaffold(
            appBar: AppBar(title: const Text('任务详情')),
            body: const Center(
              child: CircularProgressIndicator(semanticsLabel: '正在读取任务'),
            ),
          );
        }
        if (state.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('任务详情')),
            body: EmptyState(
              icon: Icons.error_outline_rounded,
              title: '读取任务记录失败',
              message: '可以重新读取这条本地记录。',
              actionLabel: '重新读取',
              onAction: () => setState(_load),
            ),
          );
        }
        return _buildPage(state.data);
      },
    );
  }

  Widget _buildPage(GenerationJob? job) {
    if (job == null ||
        (job.status != JobStatus.failed && job.status != JobStatus.cancelled)) {
      return Scaffold(
        appBar: AppBar(title: const Text('任务详情')),
        body: const EmptyState(
          icon: Icons.info_outline_rounded,
          title: '没有失败详情',
          message: '请返回作品列表查看当前任务状态。',
        ),
      );
    }
    final String? engineName = AppScope.of(context).controller
        .providerById(job.providerProfileId)
        ?.displayName;
    return Scaffold(
      appBar: AppBar(
        title: Text(job.status == JobStatus.cancelled ? '取消详情' : '失败详情'),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            AppSpacing.x3,
            AppSpacing.screenH,
            AppSpacing.x8,
          ),
          children: <Widget>[
            GenerationFailureDetails(job: job, engineName: engineName),
          ],
        ),
      ),
    );
  }
}
