import 'package:material_ui/material_ui.dart';

import '../core/widgets/generation_queue_badge.dart';
import 'app_services.dart';
import 'router.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';

class LenscriptApp extends StatefulWidget {
  const LenscriptApp({super.key, required this.services});

  final AppServices services;

  @override
  State<LenscriptApp> createState() => _LenscriptAppState();
}

class _LenscriptAppState extends State<LenscriptApp> with WidgetsBindingObserver {
  int _themeEpoch = 0;
  String? _lastMode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastMode = widget.services.controller.preferences.themeMode;
    widget.services.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.services.controller.removeListener(_onChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onChanged() {
    final String mode = widget.services.controller.preferences.themeMode;
    String? restoreLocation;
    if (mode != _lastMode) {
      _lastMode = mode;
      restoreLocation =
          appRouter.routerDelegate.currentConfiguration.uri.toString();
      // 主题切换时重建 MaterialApp，确保所有页面（含未监听 Theme 的自定义组件）都按新配色重绘。
      _themeEpoch++;
    }
    if (mounted) setState(() {});
    if (restoreLocation != null && restoreLocation.isNotEmpty && restoreLocation != '/') {
      WidgetsBinding.instance.addPostFrameCallback((_) => appRouter.go(restoreLocation!));
    }
  }

  @override
  void didChangePlatformBrightness() {
    if (widget.services.controller.preferences.themeMode == 'system') {
      final String location =
          appRouter.routerDelegate.currentConfiguration.uri.toString();
      _themeEpoch++;
      if (mounted) setState(() {});
      if (location.isNotEmpty && location != '/') {
        WidgetsBinding.instance.addPostFrameCallback((_) => appRouter.go(location));
      }
    } else if (mounted) {
      setState(() {});
    }
  }

  bool _useDark() {
    final String mode = widget.services.controller.preferences.themeMode;
    if (mode == 'light') return false;
    if (mode == 'dark') return true;
    return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = _useDark();
    AppColors.palette = dark ? AppPalette.dark : AppPalette.light;
    return AppScope(
      services: widget.services,
      child: MaterialApp.router(
        key: ValueKey<String>('lenscript_app_$_themeEpoch'),
        title: 'Lenscript',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(dark: dark),
        routerConfig: appRouter,
        builder: (BuildContext context, Widget? child) {
          return Stack(
            children: <Widget>[
              ?child,
              Positioned(
                top: MediaQuery.of(context).padding.top + 62,
                right: 12,
                child: const GenerationQueueBadge(),
              ),
            ],
          );
        },
      ),
    );
  }
}
