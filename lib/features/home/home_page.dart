import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/models/generation_job.dart';
import '../../core/models/skill.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ls_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skill_card.dart';

class _HomeData {
  const _HomeData({required this.skills, required this.works});
  final List<Skill> skills;
  final List<GenerationJob> works;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Future<_HomeData>? _future;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _load();
    }
  }

  void _load() {
    final AppServices s = AppScope.of(context);
    setState(() {
      _future = () async {
        final List<Skill> skills = await s.skillRepo.loadSkills();
        final List<GenerationJob> works = await s.historyRepo.all(limit: 12);
        return _HomeData(skills: skills, works: works);
      }();
    });
  }

  void _startFlow() => context.push('/pick');
  void _openSkill(Skill skill) => context.push('/skills/${skill.id}');

  void _useSkill(Skill skill) {
    AppScope.of(context).draft.applySkill(skill);
    context.push('/pick');
  }

  @override
  Widget build(BuildContext context) {
    final AppServices s = AppScope.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          backgroundColor: AppColors.surfaceElevated,
          onRefresh: () async {
            _load();
            await _future;
          },
          child: FutureBuilder<_HomeData>(
            future: _future,
            builder: (context, snapshot) {
              final _HomeData? data = snapshot.data;
              return ListView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenH, AppSpacing.x2, AppSpacing.screenH, AppSpacing.x8),
                children: <Widget>[
                  _topBar(context),
                  const SizedBox(height: AppSpacing.x4),
                  Text('用语言重塑影像', style: AppTypography.display),
                  const SizedBox(height: 4),
                  Text('Lenscript · 把想法说给照片听',
                      style: AppTypography.body.copyWith(color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpacing.x5),
                  InkWell(onTap: _startFlow, borderRadius: AppRadius.allLarge, child: _heroCard()),
                  const SizedBox(height: AppSpacing.x4),
                  PrimaryButton(
                    label: '开始修图',
                    icon: Icons.add_photo_alternate_outlined,
                    onPressed: _startFlow,
                  ),
                  const SizedBox(height: AppSpacing.x5),
                  _quickActions(context, s),
                  const SizedBox(height: AppSpacing.x6),
                  SectionHeader(
                    title: '最近编辑',
                    actionLabel: data?.works.isNotEmpty == true ? '全部' : null,
                    onAction: () => context.go('/works'),
                  ),
                  const SizedBox(height: AppSpacing.x2),
                  _recentWorks(context, data?.works ?? const <GenerationJob>[]),
                  const SizedBox(height: AppSpacing.x6),
                  SectionHeader(
                    title: '灵感广场',
                    actionLabel: '查看更多',
                    onAction: () => context.go('/skills'),
                    icon: Icons.auto_awesome,
                  ),
                  const SizedBox(height: AppSpacing.x2),
                  _featuredSkills(s, data?.skills ?? const <Skill>[]),
                  const SizedBox(height: AppSpacing.x6),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: AppColors.goldGradient),
            borderRadius: AppRadius.allSmall,
          ),
          child: Icon(Icons.auto_awesome, size: 20, color: AppColors.primaryOn),
        ),
        const SizedBox(width: AppSpacing.x2),
        Text('Lenscript', style: AppTypography.section.copyWith(letterSpacing: 0.3)),
        const Spacer(),
        IconButton(
          onPressed: () => context.go('/skills'),
          icon: const Icon(Icons.search_rounded),
          tooltip: '搜索技能',
        ),
        IconButton(
          onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('暂无新通知')),
          ),
          icon: const Icon(Icons.notifications_none_rounded),
          tooltip: '通知',
        ),
      ],
    );
  }

  Widget _heroCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        children: <Widget>[
          AspectRatio(
            aspectRatio: 16 / 9,
            child: AppImage('assets/demo/demo_landscape.jpg', width: double.infinity),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Colors.transparent,
                    AppColors.photoScrim,
                    AppColors.photoScrim,
                  ],
                  stops: const <double>[0.12, 0.52, 1.0],
                ),
              ),
            ),
          ),
          Positioned(
            left: AppSpacing.x4,
            right: AppSpacing.x4,
            bottom: AppSpacing.x4,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.photoScrim,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.primary.withValues(alpha: 0.5)),
                        ),
                        child: Text('AI 智能修图',
                            style: AppTypography.caption.copyWith(color: AppColors.onPhoto)),
                      ),
                      const SizedBox(height: 8),
                      Text('一键提升照片质感', style: AppTypography.section.copyWith(color: AppColors.onPhoto)),
                      const SizedBox(height: 2),
                      Text('光影优化 · 色彩增强 · 氛围重塑', style: AppTypography.caption.copyWith(color: AppColors.onPhoto)),
                    ],
                  ),
                ),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                  child: Icon(Icons.arrow_forward_rounded, color: AppColors.primaryOn),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickActions(BuildContext context, AppServices s) {
    final List<_QuickAction> actions = <_QuickAction>[
      _QuickAction('灵感', Icons.auto_awesome_outlined, () => context.go('/skills')),
      _QuickAction('我的收藏', Icons.star_border_rounded,
          () => context.go('/skills?filter=favorites')),
      _QuickAction('批量处理', Icons.layers_outlined, () => context.push('/batch')),
    ];
    return Row(
      children: List<Widget>.generate(actions.length, (i) {
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i == actions.length - 1 ? 0 : AppSpacing.x3),
            child: LsCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.x4, horizontal: 8),
              onTap: actions[i].onTap,
              child: Column(
                children: <Widget>[
                  Icon(actions[i].icon, color: AppColors.primary, size: 24),
                  const SizedBox(height: 8),
                  Text(actions[i].label,
                      style: AppTypography.caption.copyWith(color: AppColors.textPrimary)),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _recentWorks(BuildContext context, List<GenerationJob> works) {
    final List<GenerationJob> items =
        works.where((w) => w.resultLocalPath != null && w.status.name == 'succeeded').toList();
    if (items.isEmpty) {
      return LsCard(
        child: Row(
          children: <Widget>[
            Icon(Icons.photo_library_outlined, color: AppColors.textTertiary),
            const SizedBox(width: AppSpacing.x3),
            Expanded(
              child: Text('还没有修图记录，点击「开始修图」创作第一张作品',
                  style: AppTypography.caption),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      height: 108,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.x3),
        itemBuilder: (context, i) {
          final GenerationJob job = items[i];
          return GestureDetector(
            onTap: () => context.push('/result/${job.jobId}'),
            child: ClipRRect(
              borderRadius: AppRadius.allMedium,
              child: SizedBox(
                width: 108,
                height: 108,
                child: AppImage(job.resultLocalPath, width: 108, height: 108),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _featuredSkills(AppServices s, List<Skill> skills) {
    if (skills.isEmpty) {
      return const EmptyState(
        icon: Icons.auto_awesome_outlined,
        title: '技能库加载中',
        compact: true,
      );
    }
    final List<Skill> featured = skills.take(4).toList();
    return SizedBox(
      height: 268,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: featured.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.x3),
        itemBuilder: (context, i) {
          final Skill skill = featured[i];
          return SizedBox(
            width: 220,
            child: SkillCard(
              skill: skill,
              favorite: s.controller.isFavorite(skill.id),
              onUse: () => _useSkill(skill),
              onTap: () => _openSkill(skill),
              onFavorite: () => s.controller.toggleFavorite(skill.id),
            ),
          );
        },
      ),
    );
  }
}

class _QuickAction {
  const _QuickAction(this.label, this.icon, this.onTap);
  final String label;
  final IconData icon;
  final VoidCallback onTap;
}
