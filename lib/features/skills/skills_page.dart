import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/models/skill.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/status_pill.dart';

class SkillsPage extends StatefulWidget {
  const SkillsPage({super.key, this.initialFilter});

  /// 来自路由 query：'favorites' 表示进入即筛选「我的收藏」。
  final String? initialFilter;

  @override
  State<SkillsPage> createState() => _SkillsPageState();
}

class _SkillsPageState extends State<SkillsPage> {
  static const List<String> _categories = <String>[
    '全部', '收藏', '多图', '人像', '复古', '创意', '合成', '修复', '电商', '风景', '风格化', '旅行', '航拍', '街拍', '色彩', '光影',
  ];
  String _category = '全部';
  String _query = '';
  Future<List<Skill>>? _future;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _category = widget.initialFilter == 'favorites' ? '收藏' : '全部';
  }

  @override
  void didUpdateWidget(covariant SkillsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialFilter != oldWidget.initialFilter) {
      setState(() {
        _category = widget.initialFilter == 'favorites' ? '收藏' : '全部';
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= AppScope.of(context).skillRepo.loadSkills();
  }

  void _use(Skill skill) {
    AppScope.of(context).draft.applySkill(skill);
    context.push('/pick');
  }

  @override
  Widget build(BuildContext context) {
    final AppServices s = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('灵感'),
        actions: <Widget>[
          IconButton(
            tooltip: '新建自定义技能',
            onPressed: () => context.push('/skills/new'),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH, AppSpacing.x1, AppSpacing.screenH, AppSpacing.x2),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                hintText: '搜索技能 / 标签 / 效果',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.x2),
              itemBuilder: (context, i) {
                final String c = _categories[i];
                final bool active = _category == c;
                return ChoiceChip(
                  label: Text(c),
                  selected: active,
                  onSelected: (_) => setState(() => _category = c),
                  labelStyle: AppTypography.caption.copyWith(
                    color: active ? AppColors.primaryOn : AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  backgroundColor: AppColors.surface,
                  selectedColor: AppColors.primary,
                  side: BorderSide(color: active ? AppColors.primary : AppColors.divider),
                  showCheckmark: false,
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.x2),
          Expanded(
            child: FutureBuilder<List<Skill>>(
              future: _future,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final List<Skill> all = snapshot.data!;
                return ListenableBuilder(
                  listenable: s.controller,
                  builder: (context, _) {
                    final Set<String> favs = s.controller.favorites;
                    final List<Skill> filtered = all.where((sk) {
                      final bool catOk = _category == '全部' ||
                          (_category == '收藏'
                              ? favs.contains(sk.id)
                              : _category == '多图'
                                  ? sk.supportsMultipleImages
                                  : sk.category == _category);
                      final bool qOk = _query.isEmpty ||
                          sk.title.contains(_query) ||
                          sk.summary.contains(_query) ||
                          sk.tags.any((t) => t.contains(_query));
                      return catOk && qOk;
                    }).toList();
                    if (filtered.isEmpty) {
                      return EmptyState(
                        icon: _category == '收藏'
                            ? Icons.star_border_rounded
                            : Icons.auto_awesome_outlined,
                        title: _category == '收藏' ? '还没有收藏的技能' : '没有匹配的技能',
                        message: _category == '收藏'
                            ? '在列表里点每项右侧的星号即可收藏'
                            : '换个关键词或分类试试',
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screenH, AppSpacing.x2, AppSpacing.screenH, AppSpacing.x8),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.x3),
                      itemBuilder: (context, i) => _row(s, filtered[i]),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(AppServices s, Skill skill) {
    final bool fav = s.controller.isFavorite(skill.id);
    return Material(
      color: AppColors.surface,
      borderRadius: AppRadius.allLarge,
      child: InkWell(
        borderRadius: AppRadius.allLarge,
        onTap: () => context.push('/skills/${skill.id}'),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.x3),
          decoration: BoxDecoration(
            borderRadius: AppRadius.allLarge,
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: AppRadius.allMedium,
                child: AppImage(skill.coverAsset, width: 76, height: 76),
              ),
              const SizedBox(width: AppSpacing.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(skill.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodyStrong),
                        ),
                        if (skill.isCustom) ...<Widget>[
                          const SizedBox(width: 6),
                          StatusPill(label: '自定义', color: AppColors.accentCool),
                        ],
                        if (skill.supportsMultipleImages) ...<Widget>[
                          const SizedBox(width: 6),
                          StatusPill(label: '需${skill.imageCountLabel}', color: AppColors.warning),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(skill.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: skill.tags
                          .take(3)
                          .map((t) => Text('#$t',
                              style: AppTypography.caption
                                  .copyWith(color: AppColors.textTertiary, fontSize: 11)))
                          .toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.x2),
              Column(
                children: <Widget>[
                  IconButton(
                    onPressed: () => s.controller.toggleFavorite(skill.id),
                    icon: Icon(
                      fav ? Icons.star_rounded : Icons.star_border_rounded,
                      color: fav ? AppColors.primary : AppColors.textTertiary,
                    ),
                    tooltip: fav ? '取消收藏' : '收藏',
                  ),
                  SizedBox(
                    height: 30,
                    child: FilledButton(
                      onPressed: () => _use(skill),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.primaryOn,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        minimumSize: const Size(0, 30),
                        shape: const StadiumBorder(),
                        textStyle: AppTypography.caption
                            .copyWith(color: AppColors.primaryOn, fontWeight: FontWeight.w700),
                      ),
                      child: const Text('使用'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
