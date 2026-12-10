import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/icons/remix_icon.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../profile/presentation/views/profile_view.dart';
import 'dev_activity_view.dart';
import 'dev_dashboard_view.dart';
import 'dev_issues_view.dart';
import 'dev_projects_view.dart';
import 'dev_tasks_view.dart';

class DevShellView extends ConsumerStatefulWidget {
  const DevShellView({super.key});

  @override
  ConsumerState<DevShellView> createState() => _DevShellViewState();
}

class _DevShellViewState extends ConsumerState<DevShellView> {
  int _index = 0;

  static const _titles = [
    'Dashboard',
    'My Tasks',
    'Projects',
    'Issues',
    'Activity',
    'Profile',
  ];

  @override
  Widget build(BuildContext context) {
    final pages = const [
      DevDashboardView(),
      DevTasksView(),
      DevProjectsView(),
      DevIssuesView(),
      DevActivityView(),
      ProfileView(),
    ];

    return Scaffold(
      appBar: AppAppBar(
        title: _titles[_index],
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: const RemixIcon(AppIcon.notifications),
            onPressed: () => context.push('/notifications'),
          ),
        ],
      ),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: RemixIcon(AppIcon.home), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Remix.task_line), label: 'Tasks'),
          NavigationDestination(icon: RemixIcon(AppIcon.grid), label: 'Projects'),
          NavigationDestination(icon: Icon(Remix.bug_line), label: 'Issues'),
          NavigationDestination(icon: Icon(Remix.history_line), label: 'Activity'),
          NavigationDestination(icon: RemixIcon(AppIcon.profile), label: 'Profile'),
        ],
      ),
    );
  }
}
