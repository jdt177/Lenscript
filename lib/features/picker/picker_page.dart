import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/media/image_import_service.dart';
import '../../core/models/skill.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/ls_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';

/// 选择图片：低权限。可从系统相册选择，或使用内置示例照片体验。
class PickerPage extends StatefulWidget {
  const PickerPage({super.key});

  @override
  State<PickerPage> createState() => _PickerPageState();
}

class _PickerPageState extends State<PickerPage> {
  static const List<String> _demos = <String>[
    'assets/demo/demo_portrait.jpg',
    'assets/demo/demo_landscape.jpg',
    'assets/demo/demo_night.jpg',
    'assets/demo/demo_film.jpg',
    'assets/demo/demo_quality.jpg',
    'assets/demo/demo_warm.jpg',
  ];

  String? _selected;
  bool _busy = false;

  Future<void> _pickFromGallery() async {
    final AppServices s = AppScope.of(context);
    setState(() => _busy = true);
    try {
      final Skill? skill = s.draft.skill;
      if (skill != null && skill.maxImages > 1) {
        final List<ImportedImage> imgs =
            await s.imageImport.pickMultipleFromGallery(limit: skill.maxImages);
        if (imgs.isEmpty) return;
        s.draft.setImages(imgs, keepPrompt: true);
      } else {
        final ImportedImage? img = await s.imageImport.pickFromGallery();
        if (img == null) return;
        s.draft.setImages(<ImportedImage>[img], keepPrompt: true);
      }
      if (!mounted) return;
      context.push('/editor');
    } catch (e) {
      _toast('选择照片失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _next() async {
    if (_selected == null) return;
    final AppServices s = AppScope.of(context);
    final Skill? skill = s.draft.skill;
    if (skill != null && skill.isMultiImage) {
      _toast('该技能需要 ${skill.imageCountLabel}照片，请使用相册多选');
      return;
    }
    setState(() => _busy = true);
    try {
      final ImportedImage img = await s.imageImport.importAsset(_selected!);
      await _applyImage(img);
    } catch (e) {
      _toast('导入示例照片失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _applyImage(ImportedImage img) async {
    final AppServices s = AppScope.of(context);
    final bool keep = s.draft.skill != null;
    s.draft.setImage(img, keepPrompt: keep);
    if (!mounted) return;
    context.push('/editor');
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('选择图片'),
        actions: <Widget>[
          TextButton.icon(
            onPressed: _busy ? null : _pickFromGallery,
            icon: const Icon(Icons.photo_library_outlined, size: 18),
            label: const Text('相册'),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenH, AppSpacing.x2, AppSpacing.screenH, AppSpacing.x4),
              children: <Widget>[
                LsCard(
                  onTap: _busy ? null : _pickFromGallery,
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.goldGlow,
                          borderRadius: AppRadius.allMedium,
                        ),
                        child: Icon(Icons.add_photo_alternate_outlined,
                            color: AppColors.primary),
                      ),
                      const SizedBox(width: AppSpacing.x3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text('从手机相册选择', style: AppTypography.bodyStrong),
                            const SizedBox(height: 2),
                            Text('使用系统照片选择器，仅获取你选中的照片',
                                style: AppTypography.caption),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: AppColors.textTertiary),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.x5),
                const SectionHeader(title: '示例照片', icon: Icons.photo_outlined),
                Text('内置示例照片仅用于体验流程，不替代你的真实照片。',
                    style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
                const SizedBox(height: AppSpacing.x3),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _demos.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                  ),
                  itemBuilder: (context, i) {
                    final String asset = _demos[i];
                    final bool selected = _selected == asset;
                    return GestureDetector(
                      onTap: () => setState(() => _selected = asset),
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: AppRadius.allMedium,
                            child: AppImage(asset, width: double.infinity),
                          ),
                          if (selected)
                            DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: AppRadius.allMedium,
                                border: Border.all(color: AppColors.primary, width: 2.5),
                                color: AppColors.primary.withValues(alpha: 0.08),
                              ),
                            ),
                          Positioned(
                            right: 6,
                            top: 6,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: selected ? AppColors.primary : AppColors.scrim,
                                border: Border.all(color: Colors.white70),
                              ),
                              child: selected
                                  ? Icon(Icons.check, size: 14, color: AppColors.primaryOn)
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.x4),
                Text('支持 JPG / PNG / WebP；HEIC / RAW 等格式尚未验证。',
                    style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenH, AppSpacing.x2, AppSpacing.screenH, AppSpacing.x3),
              child: PrimaryButton(
                label: _selected == null ? '请选择一张照片' : '下一步',
                icon: Icons.arrow_forward_rounded,
                loading: _busy,
                onPressed: _selected == null || _busy ? null : _next,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
