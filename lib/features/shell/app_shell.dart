import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_services.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';

/// 底部主导航（可复用于截图/预览）。
class LsBottomNav extends StatelessWidget {
  const LsBottomNav({super.key, required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const List<_NavItem> _items = <_NavItem>[
    _NavItem(label: '首页', icon: Icons.home_outlined, activeIcon: Icons.home_rounded),
    _NavItem(label: '灵感', icon: Icons.auto_awesome_outlined, activeIcon: Icons.auto_awesome),
    _NavItem(label: '作品', icon: Icons.collections_outlined, activeIcon: Icons.collections),
    _NavItem(label: '我的', icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.divider, width: 0.6)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: AppSpacing.bottomNavHeight,
            child: Row(
              children: List<Widget>.generate(_items.length, (int i) {
                final _NavItem item = _items[i];
                final bool selected = i == currentIndex;
                return Expanded(
                  child: InkResponse(
                    onTap: () => onTap(i),
                    radius: 42,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          selected ? item.activeIcon : item.icon,
                          size: 24,
                          color: selected ? AppColors.primary : AppColors.textTertiary,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          style: AppTypography.caption.copyWith(
                            color: selected ? AppColors.primary : AppColors.textTertiary,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

/// 底部主导航 Shell：首页 / 技能 / 作品 / 我的。
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final AppServices services = AppScope.of(context);
    return ListenableBuilder(
      listenable: services.queue,
      builder: (BuildContext context, _) {
        final bool busy = services.queue.isBusy;
        return PopScope(
          canPop: !busy,
          onPopInvokedWithResult: (bool didPop, _) async {
            if (didPop || !busy) return;
            final bool? ok = await showDialog<bool>(
              context: context,
              builder: (BuildContext ctx) => AlertDialog(
                title: const Text('有任务正在运行'),
                content: const Text('退出应用会中断正在排队/生成的图片。确定要退出吗？'),
                actions: <Widget>[
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('继续等待')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('确定退出')),
                ],
              ),
            );
            if (ok == true) {
              services.queue.cancelAll();
              await SystemNavigator.pop();
            }
          },
          child: _buildScaffold(navigationShell),
        );
      },
    );
  }

  Widget _buildScaffold(StatefulNavigationShell navigationShell) {
    final int index = navigationShell.currentIndex;
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: LsBottomNav(
        currentIndex: index,
        onTap: (i) => navigationShell.goBranch(i, initialLocation: i == index),
      ),
    );
  }
}

class _NavItem {
  const _NavItem({required this.label, required this.icon, required this.activeIcon});
  final String label;
  final IconData icon;
  final IconData activeIcon;
}
