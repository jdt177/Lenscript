import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/media/image_import_service.dart';
import '../../core/models/enums.dart';
import '../../core/models/generation_job.dart';
import '../../core/models/provider_profile.dart';
import '../../core/models/skill.dart';
import '../../core/services/generation_queue.dart';
import '../../core/services/generation_service.dart';
import '../../core/services/prompt_guard.dart';
import '../../core/services/upload_consent.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/ls_card.dart';
import '../../core/widgets/primary_button.dart';

class BatchPage extends StatefulWidget {
  const BatchPage({super.key});

  @override
  State<BatchPage> createState() => _BatchPageState();
}

class _BatchPageState extends State<BatchPage> {
  final TextEditingController _prompt = TextEditingController();
  List<ImportedImage> _images = <ImportedImage>[];
  List<Skill> _skills = <Skill>[];
  Skill? _skill;
  bool _startedLoading = false;
  bool _busy = false;
  bool _picking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_startedLoading) return;
    _startedLoading = true;
    _loadSkills();
  }

  @override
  void dispose() {
    _prompt.dispose();
    super.dispose();
  }

  Future<void> _loadSkills() async {
    final AppServices s = AppScope.of(context);
    // 批量处理是「每张图各自生成一个任务」，不适用于需要多图输入的合成技能。
    final List<Skill> list = (await s.skillRepo.loadSkills())
        .where((Skill skill) => !skill.isMultiImage)
        .toList(growable: false);
    if (mounted) setState(() => _skills = list);
  }

  Future<void> _pickImages() async {
    if (_busy || _picking) return;
    final AppServices s = AppScope.of(context);
    setState(() => _picking = true);
    try {
      final List<ImportedImage> picked = await s.imageImport.pickMultipleFromGallery(
        limit: GenerationQueueController.maxBatchSize,
      );
      if (!mounted || picked.isEmpty) return;
      setState(() => _images = picked);
    } on FormatException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast('选择图片失败：$e');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _chooseSkill() async {
    final (Skill?,)? picked = await showModalBottomSheet<(Skill?,)>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext ctx) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.7,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.x5, AppSpacing.x1, AppSpacing.x5, AppSpacing.x2),
                  child: Text('选择风格技能（可选）', style: AppTypography.section),
                ),
                ListTile(
                  leading: Icon(Icons.block_rounded, color: AppColors.textTertiary),
                  title: const Text('不使用技能'),
                  subtitle: const Text('仅使用下面的提示词'),
                  onTap: () => Navigator.pop(ctx, (null,)),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.builder(
                    itemCount: _skills.length,
                    itemBuilder: (BuildContext _, int i) {
                      final Skill skill = _skills[i];
                      return ListTile(
                        leading: ClipRRect(
                          borderRadius: AppRadius.allSmall,
                          child: AppImage(skill.coverAsset, width: 44, height: 44),
                        ),
                        title: Text(skill.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(skill.category, maxLines: 1),
                        onTap: () => Navigator.pop(ctx, (skill,)),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (picked != null && mounted) setState(() => _skill = picked.$1);
  }

  Future<void> _start() async {
    if (_busy || _picking) return;
    final AppServices s = AppScope.of(context);
    final List<ImportedImage> images = List<ImportedImage>.of(_images);
    if (images.isEmpty) {
      _toast('请先选择至少一张图片');
      return;
    }
    final Skill? skill = _skill;
    final String text = _prompt.text.trim();
    if (skill == null && text.isEmpty) {
      _toast('请输入提示词或选择一个风格技能');
      return;
    }
    final String resolved = skill?.resolvePrompt(userPrompt: text) ?? text;
    final String? canvas = PromptGuard.selectCanvas(text, skill?.canvasAspectRatio);

    setState(() => _busy = true);
    bool submitted = false;
    try {
      final ProviderProfile? provider = await prepareImageUpload(
        context,
        controller: s.controller,
        provider: s.controller.preferredProvider,
        imageCount: images.length,
      );
      if (provider == null || !mounted) return;
      await s.controller.rememberEngine(provider.id);

      final DateTime now = DateTime.now();
      final List<QueuedGeneration> batch = <QueuedGeneration>[];
      for (final ImportedImage image in images) {
        batch.add(QueuedGeneration(
          job: GenerationJob(
            jobId: GenerationService.newJobId(),
            createdAt: now,
            updatedAt: now,
            status: JobStatus.draft,
            sourceLocalPath: image.path,
            selectedSkillId: skill?.id,
            selectedSkillVersion: skill?.version,
            originalPrompt: text.isEmpty ? (skill?.title ?? '') : text,
            resolvedPrompt: resolved,
            negativePrompt: skill?.negativePrompt,
            providerProfileId: provider.id,
            adapterProtocol: provider.protocolType.id,
            modelId: provider.modelId,
            supportedOptionsSnapshot: <String, Object?>{
              'size': provider.settings['size'],
              'quality': s.controller.preferences.quality,
              PromptGuard.canvasOption: ?canvas,
            },
            isMock: provider.protocolType == ProtocolType.mock,
          ),
          profile: provider,
          label: skill?.title ?? '批量修图',
        ));
      }
      s.queue.enqueueBatch(batch);
      submitted = true;
      _toast('已加入生成队列 ${batch.length} 张，可返回继续挑图');
      context.go('/home');
    } finally {
      if (mounted && !submitted) setState(() => _busy = false);
    }
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final AppServices s = AppScope.of(context);
    final ProviderProfile? provider = s.controller.preferredProvider;
    final String engineLabel = provider == null
        ? '未配置引擎 · 点击前往设置'
        : '${provider.displayName} · ${provider.modelId.isEmpty ? provider.protocolType.label : provider.modelId}';
    return Scaffold(
      appBar: AppBar(title: const Text('批量处理')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH, AppSpacing.x2, AppSpacing.screenH, AppSpacing.x8),
        children: <Widget>[
          LsCard(
            onTap: _busy || _picking ? null : _pickImages,
            child: Row(
              children: <Widget>[
                Icon(Icons.add_photo_alternate_outlined,
                    size: 22, color: AppColors.primary),
                const SizedBox(width: AppSpacing.x3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('选择多张图片', style: AppTypography.bodyStrong),
                      const SizedBox(height: 2),
                      Text(
                        _picking
                            ? '正在导入图片…'
                            : _images.isEmpty
                                ? '从相册选择，每批最多 ${GenerationQueueController.maxBatchSize} 张'
                                : '已选 ${_images.length}/${GenerationQueueController.maxBatchSize} 张 · 可重新选择',
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, size: 18, color: AppColors.textTertiary),
              ],
            ),
          ),
          if (_images.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.x3),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: _images.length,
              itemBuilder: (BuildContext _, int i) {
                return ClipRRect(
                  borderRadius: AppRadius.allMedium,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      AppImage(_images[i].path),
                      PositionedDirectional(
                        top: AppSpacing.x1,
                        end: AppSpacing.x1,
                        child: IconButton(
                          tooltip: '移除第 ${i + 1} 张图片',
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.scrim,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.square(AppSpacing.minTouchTarget),
                          ),
                          onPressed: _busy || _picking
                              ? null
                              : () => setState(() => _images.removeAt(i)),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: AppSpacing.x3),
          LsCard(
            onTap: _chooseSkill,
            child: Row(
              children: <Widget>[
                Icon(Icons.auto_awesome_outlined, size: 20, color: AppColors.primary),
                const SizedBox(width: AppSpacing.x3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('风格技能（可选）', style: AppTypography.bodyStrong),
                      const SizedBox(height: 2),
                      Text(_skill?.title ?? '不选择技能，仅用提示词',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, size: 18, color: AppColors.textTertiary),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.x3),
          TextField(
            controller: _prompt,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              hintText: '描述你想要的统一风格或处理要求（可选）',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: AppSpacing.x3),
          LsCard(
            onTap: () => context.push('/settings/providers'),
            child: Row(
              children: <Widget>[
                Icon(
                  provider != null ? Icons.memory_rounded : Icons.error_outline_rounded,
                  size: 18,
                  color: provider != null ? AppColors.success : AppColors.warning,
                ),
                const SizedBox(width: AppSpacing.x2),
                Text('当前引擎', style: AppTypography.caption),
                const SizedBox(width: AppSpacing.x2),
                Expanded(
                  child: Text(engineLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption
                          .copyWith(color: AppColors.textPrimary)),
                ),
                Icon(Icons.chevron_right, size: 18, color: AppColors.textTertiary),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.x5),
          PrimaryButton(
            label: _images.isEmpty ? '请先选择图片' : '开始批量生成（${_images.length} 张）',
            icon: Icons.playlist_add_check_rounded,
            loading: _busy,
            onPressed: _images.isEmpty || _busy || _picking ? null : _start,
          ),
          const SizedBox(height: AppSpacing.x2),
          Text('任务按引擎可用容量并行处理。遇到限流会等待后重试，结果可在「作品」查看。',
              style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
        ],
      ),
    );
  }
}
