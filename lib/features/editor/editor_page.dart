import 'dart:math' as math;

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
import '../../core/services/generation_service.dart';
import '../../core/services/prompt_guard.dart';
import '../../core/services/upload_consent.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/ls_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/status_pill.dart';
import '../generation/generation_request.dart';

/// AI 修图工作台：大幅原图预览 + 常用 Skill + 可编辑提示词 + 引擎状态 + 开始生成。
class EditorPage extends StatefulWidget {
  const EditorPage({super.key});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  final TextEditingController _promptCtrl = TextEditingController();
  final TextEditingController _textCtrl = TextEditingController();
  bool _includeMeta = true;
  bool _initialized = false;
  List<Skill> _skills = const <Skill>[];
  bool _busy = false;

  /// 本次生成临时指定的引擎（null = 跟随默认引擎）。
  String? _overrideProviderId;

  ProviderProfile? _activeProvider(AppServices s) {
    final String? oid = _overrideProviderId;
    if (oid != null) {
      for (final ProviderProfile p in s.controller.providers) {
        if (p.id == oid && p.enabled) return p;
      }
    }
    return s.controller.preferredProvider;
  }

  Future<void> _pickEngine(AppServices s) async {
    final ProviderProfile? defaultP = s.controller.defaultProvider;
    final ProviderProfile? lastP = s.controller.preferredProvider;
    final ProviderProfile? current = _activeProvider(s);
    final List<ProviderProfile> providers = s.controller.providers
        .where((ProviderProfile p) => p.enabled)
        .toList(growable: false);
    final String? choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.82,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: AppSpacing.x2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.x5, AppSpacing.x1, AppSpacing.x5, AppSpacing.x2),
                  child: Text('本次生成使用的引擎', style: AppTypography.section),
                ),
                ListTile(
                  leading: Icon(Icons.autorenew_rounded, color: AppColors.primary),
                  title: const Text('自动（上次使用的引擎）'),
                  subtitle: Text(lastP == null
                      ? '尚未使用过，将按默认引擎'
                      : '${lastP.displayName} · ${lastP.modelId}'),
                  trailing: _overrideProviderId == null
                      ? Icon(Icons.check_rounded, color: AppColors.primary)
                      : null,
                  onTap: () => Navigator.pop(ctx, '__auto__'),
                ),
                ...providers.map((ProviderProfile p) => ListTile(
                      leading: Icon(
                        p.id == defaultP?.id
                            ? Icons.star_rounded
                            : Icons.memory_rounded,
                        color: p.id == defaultP?.id
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                      title: Text(
                        p.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${p.protocolType.label} · ${p.modelId}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (p.id == defaultP?.id)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: StatusPill(
                                label: '默认',
                                color: AppColors.primary,
                              ),
                            )
                          else
                            IconButton(
                              tooltip: '设为默认引擎',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(Icons.star_border_rounded,
                                  size: 19, color: AppColors.textTertiary),
                              onPressed: () async {
                                await s.controller.setDefaultProvider(p.id);
                                await s.controller.rememberEngine(p.id);
                                if (ctx.mounted) Navigator.pop(ctx, '__refresh__');
                              },
                            ),
                          if (current?.id == p.id)
                            Icon(Icons.check_rounded, color: AppColors.primary),
                        ],
                      ),
                      onTap: () => Navigator.pop(ctx, p.id),
                    )),
                ListTile(
                  leading: Icon(Icons.tune_rounded, color: AppColors.textSecondary),
                  title: const Text('管理模型与 API'),
                  onTap: () => Navigator.pop(ctx, '__manage__'),
                ),
                const SizedBox(height: AppSpacing.x2),
              ],
            ),
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == '__refresh__') {
      setState(() {});
      return;
    }
    if (choice == '__manage__') {
      context.push('/settings/providers');
      return;
    }
    if (choice == '__auto__') {
      setState(() => _overrideProviderId = null);
      return;
    }
    await s.controller.rememberEngine(choice);
    if (!mounted) return;
    setState(() => _overrideProviderId = choice);
  }

  static const List<String> _quickPhrases = <String>[
    '提升清晰度',
    '自然肤色',
    '氛围增强',
    '光影优化',
    '降低噪点',
    '色彩通透',
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final AppServices s = AppScope.of(context);
    _promptCtrl.text = s.draft.prompt;
    _promptCtrl.addListener(() {
      s.draft.setPrompt(_promptCtrl.text);
      if (mounted) setState(() {});
    });
    s.skillRepo.loadSkills().then((skills) {
      if (mounted) setState(() => _skills = skills);
    });
  }

  @override
  void dispose() {
    _promptCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  void _applySkill(Skill skill) {
    final AppServices s = AppScope.of(context);
    s.draft.applySkill(skill);
    _promptCtrl.text = s.draft.prompt;
    _promptCtrl.selection = TextSelection.collapsed(offset: _promptCtrl.text.length);
    setState(() {});
  }

  void _appendPhrase(String phrase) {
    final String text = _promptCtrl.text;
    final String sep = text.isEmpty || text.endsWith('，') || text.endsWith('。') ? '' : '，';
    _promptCtrl.text = '$text$sep$phrase';
    _promptCtrl.selection = TextSelection.collapsed(offset: _promptCtrl.text.length);
  }

  /// 把「拍摄日期（EXIF）」与「画面文字（日期/标题等）」拼接进最终提示词。
  /// 两者都可为空；EXIF 由开关控制，日期交给模型自行判断是否在画面中体现。
  String _effectivePrompt() {
    final List<String> parts = <String>[];
    final String base = _promptCtrl.text.trim();
    if (base.isNotEmpty) parts.add(base);

    final DateTime? cap = AppScope.of(context).draft.image?.captureDate;
    if (_includeMeta && cap != null) {
      final String ds = '${cap.year}.${cap.month.toString().padLeft(2, '0')}.'
          '${cap.day.toString().padLeft(2, '0')} '
          '${cap.hour.toString().padLeft(2, '0')}:${cap.minute.toString().padLeft(2, '0')}';
      parts.add('【照片信息（仅供参考）】照片拍摄时间为 $ds；若与画面氛围相符，可在画面合适位置以简洁文字体现这个真实日期；若不适合则不要出现任何日期。严禁臆造或使用错误年份。');
    }

    final String extra = _textCtrl.text.trim();
    if (extra.isNotEmpty) {
      parts.add('【画面文字】画面中必须出现且只出现一次的文字：「$extra」。'
          '请逐字原样使用（含数字、标点与年份），不得改写或翻译；'
          '除该文字外不要添加任何其他日期、年份、时间戳、水印或文字。');
    }
    return parts.join('\n\n');
  }

  Future<void> _generate() async {
    if (_busy) return;
    final AppServices s = AppScope.of(context);
    final draft = s.draft;
    final List<ImportedImage> images = draft.images;
    if (images.isEmpty) {
      _toast('请先选择照片');
      return;
    }
    final Skill? skill = draft.skill;
    if (skill != null) {
      if (images.length < skill.minImages) {
        _toast('该技能需要至少 ${skill.minImages} 张照片，请再选择 ${skill.minImages - images.length} 张');
        return;
      }
      if (images.length > skill.maxImages) {
        _toast('该技能最多使用 ${skill.maxImages} 张照片，请减少到 ${skill.maxImages} 张以内');
        return;
      }
    }
    if (_promptCtrl.text.trim().isEmpty) {
      _toast('请输入修图提示词，或选择一个技能');
      return;
    }
    final String originalPrompt = draft.prompt;
    final String prompt = _effectivePrompt();
    final String? canvas = PromptGuard.selectCanvas(prompt, skill?.canvasAspectRatio);
    final String? parentJobId = draft.parentJobId;

    setState(() => _busy = true);
    try {
      final ProviderProfile? provider = await prepareImageUpload(
        context,
        controller: s.controller,
        provider: _activeProvider(s),
        imageCount: images.length,
      );
      if (provider == null || !mounted) return;
      await s.controller.rememberEngine(provider.id);

      final DateTime now = DateTime.now();
      final GenerationJob job = GenerationJob(
        jobId: GenerationService.newJobId(),
        createdAt: now,
        updatedAt: now,
        status: JobStatus.draft,
        sourceLocalPath: images.first.path,
        sourceLocalPaths: images.map((ImportedImage i) => i.path).toList(growable: false),
        selectedSkillId: skill?.id,
        selectedSkillVersion: skill?.version,
        originalPrompt: originalPrompt,
        resolvedPrompt: prompt,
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
        parentJobId: parentJobId,
      );
      await context.push<void>(
        '/generation',
        extra: GenerationRequest(job: job, profile: provider),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickImages(AppServices s, {bool append = false}) async {
    final Skill? skill = s.draft.skill;
    if (skill == null || skill.maxImages <= 1) {
      final ImportedImage? img = await s.imageImport.pickFromGallery();
      if (img == null) return;
      s.draft.setImages(<ImportedImage>[img], keepPrompt: true);
      return;
    }
    final int remaining = math.max(1, skill.maxImages - (append ? s.draft.imageCount : 0));
    final List<ImportedImage> picked =
        await s.imageImport.pickMultipleFromGallery(limit: remaining);
    if (picked.isEmpty) return;
    if (append) {
      s.draft.addImages(picked);
    } else {
      s.draft.setImages(picked, keepPrompt: true);
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final AppServices s = AppScope.of(context);
    return ListenableBuilder(
      listenable: s.draft,
      builder: (context, _) {
        final draft = s.draft;
        final ProviderProfile? provider = _activeProvider(s);
        final bool hasImage = draft.image != null;
        final bool canGenerate = hasImage && _promptCtrl.text.trim().isNotEmpty && !_busy;
        final double aspect = (draft.image?.width ?? 0) > 0 && (draft.image?.height ?? 0) > 0
            ? draft.image!.width / draft.image!.height
            : 4 / 3;

        return Scaffold(
          appBar: AppBar(
            title: const Text('修图工作台'),
            actions: <Widget>[
              IconButton(
                tooltip: '清空提示词',
                onPressed: () {
                  _promptCtrl.text = '';
                  setState(() {});
                },
                icon: const Icon(Icons.restart_alt_rounded),
              ),
            ],
          ),
          body: Column(
            children: <Widget>[
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenH, AppSpacing.x1, AppSpacing.screenH, AppSpacing.x4),
                  children: <Widget>[
                    _preview(draft, aspect),
                    const SizedBox(height: AppSpacing.x2),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : () => _pickImages(s),
                            icon: const Icon(Icons.photo_library_outlined, size: 18),
                            label: Text(hasImage ? '重新选择照片' : '选择照片'),
                          ),
                        ),
                        if (draft.skill != null && draft.skill!.maxImages > 1) ...<Widget>[
                          const SizedBox(width: AppSpacing.x2),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _busy || !hasImage
                                  ? null
                                  : () => _pickImages(s, append: true),
                              icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                              label: const Text('添加照片'),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (draft.skill != null && draft.skill!.isMultiImage) ...<Widget>[
                      const SizedBox(height: AppSpacing.x1),
                      Text(
                        '该技能需要 ${draft.skill!.imageCountLabel}照片，当前 ${draft.imageCount} 张',
                        style: AppTypography.caption.copyWith(
                          color: draft.imageCount < draft.skill!.minImages
                              ? AppColors.warning
                              : AppColors.textTertiary,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.x3),
                    SecondaryButton(
                      label: '基础调整 · 人像美颜',
                      icon: Icons.tune_rounded,
                      expand: true,
                      onPressed: hasImage ? () => context.push('/adjust') : null,
                    ),
                    const SizedBox(height: AppSpacing.x4),
                    if (_skills.isNotEmpty) ...<Widget>[
                      Row(
                        children: <Widget>[
                          Text('常用技能', style: AppTypography.bodyStrong),
                          const SizedBox(width: AppSpacing.x2),
                          if (draft.skill != null)
                            Flexible(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  '当前：${draft.skill!.title}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: AppTypography.caption.copyWith(color: AppColors.primary),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.x3),
                      SizedBox(
                        height: 92,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _skills.length,
                          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.x3),
                          itemBuilder: (context, i) {
                            final Skill skill = _skills[i];
                            final bool active = draft.skill?.id == skill.id;
                            return _skillChip(skill, active);
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.x5),
                    ],
                    Row(
                      children: <Widget>[
                        Text('提示词', style: AppTypography.bodyStrong),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text('（可自由编辑）',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
                        ),
                        Text('${_promptCtrl.text.characters.length}/2000',
                            style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.x2),
                    TextField(
                      controller: _promptCtrl,
                      minLines: 4,
                      maxLines: 8,
                      maxLength: 2000,
                      textInputAction: TextInputAction.newline,
                      style: AppTypography.body,
                      decoration: const InputDecoration(
                        hintText: '描述你想要的修图效果，例如：调整为暖色黄昏氛围，保持人物不变',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.x2),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _quickPhrases
                          .map((p) => ActionChip(
                                label: Text(p),
                                onPressed: () => _appendPhrase(p),
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: AppSpacing.x3),
                    Row(
                      children: <Widget>[
                        Text('画面文字', style: AppTypography.bodyStrong),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text('（可选：日期/标题，留空则不加任何文字）',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption
                                  .copyWith(color: AppColors.textTertiary)),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.x2),
                    TextField(
                      controller: _textCtrl,
                      maxLength: 60,
                      onChanged: (_) => setState(() {}),
                      style: AppTypography.body,
                      decoration: const InputDecoration(
                        hintText: '例如：2026.11.23 或 CITY & SEA',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.x2),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _includeMeta,
                      onChanged: (bool v) => setState(() => _includeMeta = v),
                      title: const Text('整合照片拍摄日期到提示词'),
                      subtitle: Text(
                        draft.image?.captureDate != null
                            ? '已读取拍摄时间，交给模型判断是否在画面中体现'
                            : '未读取到拍摄时间（不影响使用）',
                        style: AppTypography.caption
                            .copyWith(color: AppColors.textTertiary),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.x2),
                    _engineStatus(s, provider),
                    const SizedBox(height: AppSpacing.x3),
                    _finalPromptTile(),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenH, AppSpacing.x2, AppSpacing.screenH, AppSpacing.x3),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    border: Border(top: BorderSide(color: AppColors.divider, width: 0.6)),
                  ),
                  child: PrimaryButton(
                    label: hasImage ? '开始生成' : '请先选择照片',
                    icon: Icons.auto_awesome,
                    loading: _busy,
                    onPressed: canGenerate ? _generate : null,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _preview(dynamic draft, double aspect) {
    final List<ImportedImage> images = draft.images as List<ImportedImage>;
    return LsCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: AppRadius.allLarge,
        child: AspectRatio(
          aspectRatio: aspect.clamp(0.6, 1.9),
          child: images.isEmpty
              ? const Center(child: Text('尚无照片', style: AppTypography.caption))
              : Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    InteractiveViewer(
                      maxScale: 3,
                      child: AppImage(images.first.path, width: double.infinity, fit: BoxFit.contain),
                    ),
                    if (images.length > 1)
                      Positioned(
                        right: 10,
                        top: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.scrim,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '已选 ${images.length} 张',
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _skillChip(Skill skill, bool active) {
    final AppServices s = AppScope.of(context);
    final bool fav = s.controller.isFavorite(skill.id);
    return GestureDetector(
      onTap: () => _applySkill(skill),
      child: Container(
        width: 148,
        padding: const EdgeInsets.all(AppSpacing.x2),
        decoration: BoxDecoration(
          color: active ? AppColors.primary.withValues(alpha: 0.12) : AppColors.surface,
          borderRadius: AppRadius.allMedium,
          border: Border.all(
            color: active ? AppColors.primary : AppColors.cardBorder,
            width: active ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: <Widget>[
            ClipRRect(
              borderRadius: AppRadius.allSmall,
              child: AppImage(skill.coverAsset, width: 48, height: 48),
            ),
            const SizedBox(width: AppSpacing.x2),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(skill.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        color: active ? AppColors.primary : AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      )),
                  const SizedBox(height: 2),
                  Text(skill.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(fontSize: 10.5)),
                ],
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () async {
                await s.controller.toggleFavorite(skill.id);
                if (mounted) setState(() {});
              },
              child: Padding(
                padding: const EdgeInsets.only(left: 2, top: 2, bottom: 2),
                child: Icon(
                  fav ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 18,
                  color: fav ? AppColors.primary : AppColors.textTertiary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _engineStatus(AppServices s, ProviderProfile? provider) {
    final bool configured = provider != null && provider.enabled;
    final ProviderProfile? defaultP = s.controller.defaultProvider;
    final ProviderProfile? preferredP = s.controller.preferredProvider;
    final bool isOverride =
        configured && _overrideProviderId != null && provider.id != preferredP?.id;
    final String pillLabel = isOverride
        ? '临时'
        : (provider!.id == defaultP?.id ? '默认' : '上次');
    final String label = !configured
        ? '未配置 · 点击选择或前往设置'
        : '${provider.displayName} · ${provider.modelId.isEmpty ? provider.protocolType.label : provider.modelId}';
    return LsCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x4, vertical: AppSpacing.x3),
      onTap: () => _pickEngine(s),
      child: Row(
        children: <Widget>[
          Icon(
            configured ? Icons.memory_rounded : Icons.error_outline_rounded,
            size: 18,
            color: configured ? AppColors.success : AppColors.warning,
          ),
          const SizedBox(width: AppSpacing.x2),
          Text('当前引擎', style: AppTypography.caption),
          const SizedBox(width: AppSpacing.x2),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(color: AppColors.textPrimary),
            ),
          ),
          if (configured)
            StatusPill(
              label: pillLabel,
              color: isOverride ? AppColors.warning : AppColors.primary,
            ),
          const SizedBox(width: AppSpacing.x2),
          Icon(Icons.unfold_more_rounded, size: 18, color: AppColors.textTertiary),
        ],
      ),
    );
  }

  Widget _finalPromptTile() {
    return LsCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x4, vertical: AppSpacing.x3),
      onTap: () {
        final String prompt = _effectivePrompt();
        final String? canvas = AppScope.of(context).draft.skill?.canvasAspectRatio;
        final String outgoing = prompt.isEmpty ? '（空）' : PromptGuard.harden(prompt, canvasAspectRatio: canvas);
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.x5,
              AppSpacing.x4,
              AppSpacing.x5,
              AppSpacing.x5 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('最终发送的提示词', style: AppTypography.section),
                const SizedBox(height: AppSpacing.x3),
                Flexible(
                  child: SingleChildScrollView(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.x3),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: AppRadius.allMedium,
                      ),
                      child: Text(
                        outgoing,
                        style: AppTypography.body,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      child: Row(
        children: <Widget>[
          Icon(Icons.code_rounded, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.x2),
          Text('查看最终发送的提示词', style: AppTypography.caption),
          const Spacer(),
          Icon(Icons.expand_more, size: 18, color: AppColors.textTertiary),
        ],
      ),
    );
  }
}
