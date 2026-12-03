import 'package:material_ui/material_ui.dart';

import '../../app/app_controller.dart';
import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/models/enums.dart';
import '../../core/models/provider_profile.dart';
import '../../core/providers/image_edit_adapter.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ls_card.dart';
import '../../core/widgets/status_pill.dart';
import 'provider_edit_page.dart';

class ProvidersPage extends StatefulWidget {
  const ProvidersPage({super.key});

  @override
  State<ProvidersPage> createState() => _ProvidersPageState();
}

class _ProvidersPageState extends State<ProvidersPage> {
  final Set<String> _checking = <String>{};

  Future<void> _check(AppServices s, ProviderProfile p) async {
    setState(() => _checking.add(p.id));
    try {
      final ImageEditAdapter adapter = s.registry.adapterFor(p.protocolType);
      final ConnectionTestResult r = await adapter.checkConnection(p);
      await s.controller.touchProviderCheck(p, ok: r.ok, message: r.message);
      if (!mounted) return;
      _toast(r.message);
    } catch (e) {
      if (!mounted) return;
      _toast('检查失败：$e');
    } finally {
      if (mounted) setState(() => _checking.remove(p.id));
    }
  }

  Future<void> _addMock(AppServices s) async {
    final String id = AppController.newProviderId();
    final ProviderProfile p = ProviderProfile(
      id: id,
      displayName: '本地 Mock',
      protocolType: ProtocolType.mock,
      modelId: 'mock-v1',
      isDefault: s.controller.providers.isEmpty,
      capabilities: const <String>['image_input', 'image_output', 'image_edit'],
    );
    await s.controller.upsertProvider(p);
  }

  Future<void> _edit(ProviderProfile? p) async {
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => ProviderEditPage(profile: p)),
    );
    if (changed == true) setState(() {});
  }

  /// 内置「ChatGPT · GPT-Image（经 Magpie）」预设：预填协议/模型/局域网地址，Key 由用户自己填。
  Future<void> _addMagpiePreset(AppServices s) async {
    final ProviderProfile prefill = ProviderProfile(
      id: 'preset_magpie',
      displayName: 'ChatGPT · GPT-Image（Magpie）',
      protocolType: ProtocolType.openaiImages,
      modelId: 'codex/gpt-image-2',
      baseUrl: 'http://100.91.111.0:3425/v1',
      capabilities: const <String>['image_input', 'image_output', 'image_edit'],
    );
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => ProviderEditPage(prefill: prefill)),
    );
    if (changed == true) setState(() {});
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final AppServices s = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('模型与 API'),
        actions: <Widget>[
          IconButton(
            onPressed: () => _addMagpiePreset(s),
            icon: const Icon(Icons.bolt_rounded),
            tooltip: '添加 Magpie · GPT-Image 预设',
          ),
          IconButton(onPressed: () => _edit(null), icon: const Icon(Icons.add_rounded), tooltip: '添加配置'),
        ],
      ),
      body: ListenableBuilder(
        listenable: s.controller,
        builder: (context, _) {
          final List<ProviderProfile> list = s.controller.providers;
          if (list.isEmpty) {
            return Column(
              children: <Widget>[
                Expanded(
                  child: EmptyState(
                    icon: Icons.hub_outlined,
                    title: '还没有配置模型',
                    message: '你可以先用内置 Mock 离线体验完整流程，或添加一个真实的图像编辑服务。',
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screenH, 0, AppSpacing.screenH, AppSpacing.x4),
                    child: Column(
                      children: <Widget>[
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: FilledButton.icon(
                            onPressed: () => _addMock(s),
                            icon: const Icon(Icons.science_outlined),
                            label: const Text('添加内置 Mock（离线体验）'),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.x3),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: OutlinedButton.icon(
                            onPressed: () => _edit(null),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('添加真实 API 配置'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.screenH),
            children: <Widget>[
              ...list.map((p) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.x3),
                    child: _card(s, p),
                  )),
              const SizedBox(height: AppSpacing.x2),
              Text(
                '不同的图像编辑接口并不通用。只有应用已实现的协议才能被选择，避免把聊天模型误当作修图模型。',
                style: AppTypography.caption.copyWith(color: AppColors.textTertiary),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _card(AppServices s, ProviderProfile p) {
    final bool checking = _checking.contains(p.id);
    return LsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        p.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyStrong,
                      ),
                    ),
                    if (p.isDefault) ...<Widget>[
                      const SizedBox(width: 8),
                      StatusPill(label: '默认', color: AppColors.primary, filled: true),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_horiz_rounded, color: AppColors.textSecondary),
                color: AppColors.surfaceHigh,
                onSelected: (v) async {
                  if (v == 'default') {
                    await s.controller.setDefaultProvider(p.id);
                  } else if (v == 'delete') {
                    await s.controller.deleteProvider(p.id);
                  }
                },
                itemBuilder: (_) => <PopupMenuEntry<String>>[
                  if (!p.isDefault)
                    const PopupMenuItem<String>(value: 'default', child: Text('设为默认')),
                  const PopupMenuItem<String>(value: 'delete', child: Text('删除配置')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('${p.protocolType.label}', style: AppTypography.caption),
          const SizedBox(height: 2),
          Text('模型：${p.modelId.isEmpty ? '—' : p.modelId}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
          if (p.baseUrl.isNotEmpty)
            Text('地址：${p.baseUrl}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(color: AppColors.textTertiary)),
          if (p.lastCheckMessage != null) ...<Widget>[
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                Icon(
                  p.lastCheckOk == true ? Icons.check_circle_outline : Icons.error_outline,
                  size: 14,
                  color: p.lastCheckOk == true ? AppColors.success : AppColors.error,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(p.lastCheckMessage!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(fontSize: 11)),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.x3),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: checking ? null : () => _check(s, p),
                  icon: checking
                      ? const SizedBox(
                          width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.wifi_tethering_rounded, size: 16),
                  label: const Text('检查连接'),
                ),
              ),
              const SizedBox(width: AppSpacing.x3),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _edit(p),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('编辑'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
