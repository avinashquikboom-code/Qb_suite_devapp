import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../dev_chat/presentation/providers/dev_chat_providers.dart';
import '../../../dev_chat/presentation/views/dev_chat_list_view.dart';
import '../../../notifications/presentation/views/notifications_view.dart';
import 'company_admin_dashboard_view.dart';
import 'company_admin_employees_view.dart';
import 'company_admin_more_view.dart';
import 'company_admin_projects_view.dart';
import 'company_admin_teams_view.dart';

class CompanyAdminShellView extends ConsumerStatefulWidget {
  const CompanyAdminShellView({super.key});

  @override
  ConsumerState<CompanyAdminShellView> createState() =>
      _CompanyAdminShellViewState();
}

class _CompanyAdminShellViewState extends ConsumerState<CompanyAdminShellView> {
  int _index = 0;

  static const _titles = [
    'Company Admin',
    'Employees',
    'Teams',
    'Projects',
    'More',
  ];

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(devChatUnreadCountProvider).asData?.value ?? 0;

    final pages = [
      CompanyAdminDashboardView(
        onNavigateTab: (tab) => setState(() => _index = tab.clamp(0, 4)),
      ),
      const CompanyAdminEmployeesView(),
      const CompanyAdminTeamsView(),
      const CompanyAdminProjectsView(),
      const CompanyAdminMoreView(),
    ];

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) {
          setState(() => _index = 0);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
          title: Text(
            _titles[_index],
            style: AppTypography.bold.copyWith(
              fontSize: 18,
              color: AppColors.textPrimary,
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(RemixIcons.notification_3_line),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const NotificationsView()),
              ),
            ),
          ],
        ),
        body: IndexedStack(index: _index, children: pages),
        floatingActionButton: _index == 0
            ? FloatingActionButton(
                heroTag: 'company_admin_chat_fab',
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const DevChatListView()),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(RemixIcons.chat_3_line),
                    if (unread > 0)
                      Positioned(
                        right: -6,
                        top: -6,
                        child: CircleAvatar(
                          radius: 9,
                          backgroundColor: Colors.red,
                          child: Text(
                            unread > 99 ? '99+' : '$unread',
                            style: const TextStyle(fontSize: 9, color: Colors.white),
                          ),
                        ),
                      ),
                  ],
                ),
              )
            : null,
        bottomNavigationBar: NavigationBar(
          backgroundColor: Colors.white,
          indicatorColor: AppColors.primary.withValues(alpha: 0.14),
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(RemixIcons.dashboard_line),
              selectedIcon: Icon(RemixIcons.dashboard_fill),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(RemixIcons.group_line),
              selectedIcon: Icon(RemixIcons.group_fill),
              label: 'Employees',
            ),
            NavigationDestination(
              icon: Icon(RemixIcons.team_line),
              selectedIcon: Icon(RemixIcons.team_fill),
              label: 'Teams',
            ),
            NavigationDestination(
              icon: Icon(RemixIcons.folder_3_line),
              selectedIcon: Icon(RemixIcons.folder_3_fill),
              label: 'Projects',
            ),
            NavigationDestination(
              icon: Icon(RemixIcons.apps_line),
              selectedIcon: Icon(RemixIcons.apps_fill),
              label: 'More',
            ),
          ],
        ),
      ),
    );
  }
}
