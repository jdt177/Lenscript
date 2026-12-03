import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../models/skill.dart';
import 'app_image.dart';

/// 技能卡片（图文封面 + 标题 + 简介 + 标签 + 收藏/使用）。
class SkillCard extends StatelessWidget {
  const SkillCard({
    super.key,
    required this.skill,
    required this.favorite,
    required this.onUse,
    this.onFavorite,
    this.onTap,
    this.compact = false,
  });

  final Skill skill;
  final bool favorite;
  final VoidCallback onUse;
  final VoidCallback? onFavorite;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: AppRadius.allLarge,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.allLarge,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: AppRadius.allLarge,
            border: Border.all(color: AppColors.cardBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Stack(
                children: <Widget>[
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: AppImage(skill.coverAsset, width: double.infinity),
                  ),
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.scrim,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        skill.category,
                        style: AppTypography.caption.copyWith(color: Colors.white),
                      ),
                    ),
                  ),
                  if (onFavorite != null)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: IconButton(
                        onPressed: onFavorite,
                        iconSize: 20,
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.scrim,
                          minimumSize: const Size(36, 36),
                        ),
                        icon: Icon(
                          favorite ? Icons.star_rounded : Icons.star_border_rounded,
                          color: favorite ? AppColors.primary : Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.x3,
                  AppSpacing.x3,
                  AppSpacing.x2,
                  AppSpacing.x3,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      skill.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyStrong,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      skill.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption,
                    ),
                    const SizedBox(height: AppSpacing.x2),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: skill.tags
                                .take(2)
                                .map((t) => Text('#$t',
                                    style: AppTypography.caption
                                        .copyWith(color: AppColors.textTertiary, fontSize: 11)))
                                .toList(),
                          ),
                        ),
                        SizedBox(
                          height: 32,
                          child: FilledButton(
                            onPressed: onUse,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.surfaceHigh,
                              foregroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x3),
                              minimumSize: const Size(0, 32),
                              shape: const StadiumBorder(),
                              textStyle: AppTypography.caption
                                  .copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                            ),
                            child: const Text('使用'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
