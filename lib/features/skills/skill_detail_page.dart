import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/models/skill.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/ls_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/status_pill.dart';

class SkillDetailPage extends StatefulWidget {
  const SkillDetailPage({super.key, required this.skillId});
  final String skillId;

  @override
  State<SkillDetailPage> createState() => _SkillDetailPageState();
}

class _SkillDetailPageState extends State<SkillDetailPage> {
  Future<Skill?>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.skillId == 'new') {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openForm(null));
      _future = Future<Skill?>.value(null);
    } else {
      _future ??= AppScope.of(context).skillRepo.byId(widget.skillId);
    }
  }

  void _reload() {
    setState(() => _future = AppScope.of(context).skillRepo.byId(widget.skillId));
  }

  Future<void> _openForm(Skill? base) async {
    final Skill? created = await Navigator.of(context).push<Skill>(
      MaterialPageRoute<Skill>(builder: (_) => _SkillFormPage(base: base)),
    );
    if (!mounted) return;
    if (created != null) {
      if (base == null) {
        // 新建完成后回到技能库。
        context.pop();
      } else {
        _reload();
      }
    } else if (widget.skillId == 'new') {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppServices s = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.skillId == 'new' ? '新建技能' : '技能详情'),
      ),
      body: FutureBuilder<Skill?>(
        future: _future,
        builder: (context, snapshot) {
          if (widget.skillId == 'new') {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final Skill? skill = snapshot.data;
          if (skill == null) {
            return const Center(child: Text('技能不存在'));
          }
          return ListenableBuilder(
            listenable: s.controller,
            builder: (context, _) {
              final bool fav = s.controller.isFavorite(skill.id);
              return ListView(
                padding: const EdgeInsets.all(AppSpacing.screenH),
                children: <Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: AspectRatio(
                      aspectRatio: 16 / 10,
                      child: AppImage(skill.coverAsset, width: double.infinity),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.x4),
                  Row(
                    children: <Widget>[
                      Expanded(child: Text(skill.title, style: AppTypography.title)),
                      IconButton(
                        onPressed: () => s.controller.toggleFavorite(skill.id),
                        icon: Icon(
                          fav ? Icons.star_rounded : Icons.star_border_rounded,
                          color: fav ? AppColors.primary : AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: <Widget>[
                      StatusPill(label: skill.category, color: AppColors.accentCool),
                      const SizedBox(width: 8),
                      if (skill.isCustom)
                        StatusPill(label: '自定义', color: AppColors.success),
                      if (skill.supportsMultipleImages) ...<Widget>[
                        const SizedBox(width: 8),
                        StatusPill(
                          label: '需 ${skill.imageCountLabel}',
                          color: AppColors.warning,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.x3),
                  Text(skill.summary, style: AppTypography.body),
                  if (skill.description.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.x2),
                    Text(skill.description,
                        style: AppTypography.body.copyWith(color: AppColors.textSecondary)),
                  ],
                  const SizedBox(height: AppSpacing.x4),
                  LsCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('提示词模板', style: AppTypography.bodyStrong),
                        const SizedBox(height: AppSpacing.x2),
                        Text(skill.promptTemplate, style: AppTypography.body),
                        if (skill.negativePrompt != null) ...<Widget>[
                          const SizedBox(height: AppSpacing.x3),
                          Text('负向提示', style: AppTypography.caption),
                          const SizedBox(height: 4),
                          Text(skill.negativePrompt!,
                              style: AppTypography.caption.copyWith(color: AppColors.textSecondary)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.x3),
                  LsCard(
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.verified_outlined, size: 16, color: AppColors.textTertiary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text('来源：${skill.source.label}',
                              style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
                        ),
                        Text('v${skill.version}',
                            style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.x5),
                  PrimaryButton(
                    label: '使用该技能',
                    icon: Icons.auto_awesome,
                    onPressed: () {
                      s.draft.applySkill(skill);
                      context.push('/pick');
                    },
                  ),
                  const SizedBox(height: AppSpacing.x3),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openForm(skill),
                          icon: const Icon(Icons.copy_all_outlined, size: 18),
                          label: const Text('创建副本'),
                        ),
                      ),
                      if (skill.isCustom) ...<Widget>[
                        const SizedBox(width: AppSpacing.x3),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await s.skillRepo.deleteCustom(skill.id);
                              if (!mounted) return;
                              context.pop();
                            },
                            icon: const Icon(Icons.delete_outline_rounded, size: 18),
                            label: const Text('删除'),
                            style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _SkillFormPage extends StatefulWidget {
  const _SkillFormPage({this.base});
  final Skill? base;

  @override
  State<_SkillFormPage> createState() => _SkillFormPageState();
}

class _SkillFormPageState extends State<_SkillFormPage> {
  late final TextEditingController _title;
  late final TextEditingController _summary;
  late final TextEditingController _prompt;
  String _category = '创意';

  static const List<String> _cats = <String>['人像', '风景', '色彩', '光影', '修复', '创意'];

  @override
  void initState() {
    super.initState();
    final Skill? b = widget.base;
    _title = TextEditingController(text: b == null ? '' : '${b.title} 副本');
    _summary = TextEditingController(text: b?.summary ?? '');
    _prompt = TextEditingController(text: b?.promptTemplate ?? '');
    if (b != null && _cats.contains(b.category)) _category = b.category;
  }

  @override
  void dispose() {
    _title.dispose();
    _summary.dispose();
    _prompt.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _prompt.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请填写标题与提示词模板')),
      );
      return;
    }
    final Skill skill = Skill(
      id: 'lenscript.custom.${DateTime.now().millisecondsSinceEpoch}',
      version: '1.0.0',
      title: _title.text.trim(),
      category: _category,
      summary: _summary.text.trim(),
      description: '用户自定义技能副本',
      promptTemplate: _prompt.text.trim(),
      variables: const <SkillVariable>[
        SkillVariable(key: 'user_prompt', label: '补充要求', defaultValue: ''),
      ],
      tags: <String>[_category, '自定义'],
      coverAsset: widget.base?.coverAsset,
      isCustom: true,
    );
    await AppScope.of(context).skillRepo.upsertCustom(skill);
    if (!mounted) return;
    Navigator.of(context).pop(skill);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.base == null ? '新建技能' : '创建副本')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenH),
        children: <Widget>[
          const Text('标题', style: AppTypography.caption),
          const SizedBox(height: 6),
          TextField(controller: _title, decoration: const InputDecoration(hintText: '给技能起个名字')),
          const SizedBox(height: AppSpacing.x4),
          const Text('分类', style: AppTypography.caption),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _cats.map((c) {
              final bool active = _category == c;
              return ChoiceChip(
                label: Text(c),
                selected: active,
                onSelected: (_) => setState(() => _category = c),
                selectedColor: AppColors.primary,
                backgroundColor: AppColors.surface,
                labelStyle: AppTypography.caption
                    .copyWith(color: active ? AppColors.primaryOn : AppColors.textSecondary),
                side: BorderSide(color: active ? AppColors.primary : AppColors.divider),
                showCheckmark: false,
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.x4),
          const Text('一句话简介', style: AppTypography.caption),
          const SizedBox(height: 6),
          TextField(controller: _summary, decoration: const InputDecoration(hintText: '描述这个技能的效果')),
          const SizedBox(height: AppSpacing.x4),
          const Text('提示词模板（可用 {{user_prompt}} 占位补充要求）', style: AppTypography.caption),
          const SizedBox(height: 6),
          TextField(
            controller: _prompt,
            minLines: 6,
            maxLines: 12,
            style: AppTypography.body,
            decoration: const InputDecoration(hintText: '例如：请将照片调整为… 用户补充：{{user_prompt}}'),
          ),
          const SizedBox(height: AppSpacing.x5),
          PrimaryButton(label: '保存技能', icon: Icons.save_outlined, onPressed: _save),
        ],
      ),
    );
  }
}
