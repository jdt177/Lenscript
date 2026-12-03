import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../features/adjust/adjust_page.dart';
import '../features/batch/batch_page.dart';
import '../features/editor/editor_page.dart';
import '../core/models/generation_job.dart';
import '../features/generation/generation_failure_page.dart';
import '../features/generation/generation_page.dart';
import '../features/generation/generation_request.dart';
import '../features/home/home_page.dart';
import '../features/me/me_page.dart';
import '../features/picker/picker_page.dart';
import '../features/results/result_page.dart';
import '../features/settings/about_page.dart';
import '../features/settings/appearance_page.dart';
import '../features/settings/preferences_page.dart';
import '../features/settings/providers_page.dart';
import '../features/settings/settings_page.dart';
import '../features/settings/storage_page.dart';
import '../features/shell/app_shell.dart';
import '../features/skills/skill_detail_page.dart';
import '../features/skills/skills_page.dart';
import '../features/works/works_page.dart';
import 'navigation_keys.dart';
import 'theme/app_colors.dart';

final GoRouter appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/home',
  routes: <RouteBase>[
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => AppShell(navigationShell: navigationShell),
      branches: <StatefulShellBranch>[
        StatefulShellBranch(routes: <RouteBase>[
          GoRoute(path: '/home', builder: (context, state) => const HomePage()),
        ]),
        StatefulShellBranch(routes: <RouteBase>[
          GoRoute(
            path: '/skills',
            builder: (context, state) => SkillsPage(
              initialFilter: state.uri.queryParameters['filter'],
            ),
            routes: <RouteBase>[
              GoRoute(
                path: ':id',
                builder: (context, state) => SkillDetailPage(skillId: state.pathParameters['id']!),
              ),
            ],
          ),
        ]),
        StatefulShellBranch(routes: <RouteBase>[
          GoRoute(path: '/works', builder: (context, state) => const WorksPage()),
        ]),
        StatefulShellBranch(routes: <RouteBase>[
          GoRoute(path: '/me', builder: (context, state) => const MePage()),
        ]),
      ],
    ),
    GoRoute(path: '/pick', builder: (context, state) => const PickerPage()),
    GoRoute(path: '/batch', builder: (context, state) => const BatchPage()),
    GoRoute(path: '/editor', builder: (context, state) => const EditorPage()),
    GoRoute(path: '/adjust', builder: (context, state) => const AdjustPage()),
    GoRoute(
      path: '/generation',
      builder: (context, state) {
        final GenerationRequest? req = state.extra as GenerationRequest?;
        if (req == null) return const _RouteError('缺少生成任务参数');
        return GenerationPage(request: req);
      },
    ),
    GoRoute(
      path: '/result/:jobId',
      builder: (context, state) => ResultPage(jobId: state.pathParameters['jobId']!),
    ),
    GoRoute(
      path: '/failure/:jobId',
      builder: (context, state) {
        final String jobId = state.pathParameters['jobId']!;
        final Object? extra = state.extra;
        return GenerationFailurePage(
          key: ValueKey<String>(jobId),
          jobId: jobId,
          snapshot: extra is GenerationJob && extra.jobId == jobId ? extra : null,
        );
      },
    ),
    GoRoute(path: '/settings', builder: (context, state) => const SettingsPage()),
    GoRoute(path: '/settings/appearance', builder: (context, state) => const AppearancePage()),
    GoRoute(path: '/settings/providers', builder: (context, state) => const ProvidersPage()),
    GoRoute(path: '/settings/preferences', builder: (context, state) => const PreferencesPage()),
    GoRoute(path: '/settings/storage', builder: (context, state) => const StoragePage()),
    GoRoute(path: '/settings/about', builder: (context, state) => const AboutPage()),
  ],
  errorBuilder: (context, state) => Scaffold(
    backgroundColor: AppColors.background,
    body: Center(
      child: Text('页面不存在：${state.uri}',
          style: TextStyle(color: AppColors.textSecondary)),
    ),
  ),
);

class _RouteError extends StatelessWidget {
  const _RouteError(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: Text(message, style: TextStyle(color: AppColors.textSecondary))),
      );
}
