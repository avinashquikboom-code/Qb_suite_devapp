import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../dev_chat/presentation/providers/dev_chat_providers.dart';
import '../../../dev_chat/presentation/views/dev_chat_list_view.dart';
import '../../../workspace/presentation/providers/production_providers.dart';
import '../../../workspace/presentation/views/employee_screens.dart';
import '../../../workspace/presentation/views/production_pages.dart';
import 'dev_activity_view.dart';
import 'dev_dashboard_view.dart';
import 'dev_issues_view.dart';
import 'dev_overtime_view.dart';
import 'dev_projects_view.dart';
import 'dev_tasks_view.dart';

class DevShellView extends ConsumerStatefulWidget {
  const DevShellView({super.key});

  @override
  ConsumerState<DevShellView> createState() => _DevShellViewState();
}

class _DevShellViewState extends ConsumerState<DevShellView> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _index = 0;
  String _drawerItem = 'Dashboard';

  void _open(String label, Widget page) {
    setState(() => _drawerItem = label);
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  }

  void _selectTab(int index) {
    setState(() {
      _index = index;
      _drawerItem = switch (index) {
        1 => 'My Tasks',
        2 => 'Projects',
        3 => 'Issues',
        4 => 'Activity',
        5 => 'Profile',
        _ => 'Dashboard',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DevDashboardView(onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer()),
      const DevTasksView(),
      const DevProjectsView(),
      const DevIssuesView(),
      const DevActivityView(),
      const ProductionProfilePage(),
    ];

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: _DevDrawer(
        selected: _drawerItem,
        onSelect: (label) {
          Navigator.pop(context);
          switch (label) {
            case 'Dashboard':
              _selectTab(0);
            case 'My Tasks':
              _selectTab(1);
            case 'Projects':
              _selectTab(2);
            case 'Issues':
              _selectTab(3);
            case 'Activity':
              _selectTab(4);
            case 'Profile':
              _selectTab(5);
            case 'Attendance':
              _open(label, const AttendanceLogPage());
            case 'Request Overtime':
              _open(label, const DevOvertimeView());
            case 'Request Leaves':
              _open(label, const LeaveApplicationsScreen());
            case 'Expenses & Claims':
              _open(label, const ExpensesClaimsScreen());
            case 'Remote Work':
              _open(label, const RemoteWorkScreen());
            case 'Salary Slips':
              _open(label, const SalarySlipsScreen());
            case 'Settings':
              _open(label, const AccountSettingsScreen());
          }
        },
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (_index != 0 && _index != 5) _buildHeader(context),
            Expanded(child: IndexedStack(index: _index, children: pages)),
          ],
        ),
      ),
      floatingActionButton: _index == 0 ? const _HomeChatFab() : null,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              children: [
                _tab(0, 'Home', Remix.home_5_line, Remix.home_5_fill),
                _tab(1, 'Tasks', Remix.task_line, Remix.task_fill),
                _tab(2, 'Projects', Remix.folder_3_line, Remix.folder_3_fill),
                _tab(3, 'Issues', Remix.bug_line, Remix.bug_fill),
                _tab(4, 'Activity', Remix.history_line, Remix.history_fill),
                _tab(5, 'Profile', Remix.user_3_line, Remix.user_3_fill),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final title = switch (_index) {
      1 => 'My Tasks',
      2 => 'Projects',
      3 => 'Issues & Bugs',
      4 => 'Dev Activity',
      _ => AppConfig.title,
    };
    return Material(
      color: Colors.white,
      child: SizedBox(
        height: kToolbarHeight,
        child: Row(
          children: [
            const SizedBox(width: 16),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.darkPrimary],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Remix.building_2_fill,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    'DEVELOPMENT WORKSPACE',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.inter(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: AppColors.darkPrimary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Open Menu',
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              icon: const Icon(
                Remix.menu_line,
                color: AppColors.textPrimary,
                size: 24,
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }

  Widget _tab(int index, String label, IconData icon, IconData active) {
    final selected = _index == index;
    return Expanded(
      child: InkWell(
        onTap: () => _selectTab(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: selected ? AppColors.lightPrimary : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                selected ? active : icon,
                size: 20,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: AppTypography.inter(
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? AppColors.primary : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DevDrawer extends ConsumerWidget {
  const _DevDrawer({required this.selected, required this.onSelect});
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(employeeProfileProvider).asData?.value ?? {};
    final width = MediaQuery.sizeOf(context).width;
    final name = _text(profile, const ['name', 'fullName'], 'Developer');
    final code = _text(profile, const ['employeeCode', 'code'], '—');
    final desig = _text(profile, const ['designation'], 'Development');

    return Drawer(
      width: width < 360 ? width * 0.9 : 320,
      backgroundColor: Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Remix.code_s_slash_line, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppConfig.title,
                          maxLines: 2,
                          style: AppTypography.inter(fontSize: 16, fontWeight: FontWeight.w800, height: 1.15),
                        ),
                        Text(
                          'BUSINESS SUITE',
                          style: AppTypography.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: AppColors.darkPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: AppColors.primary,
                      child: Text(
                        _initials(name),
                        style: AppTypography.inter(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.inter(fontWeight: FontWeight.w800)),
                          Text(
                            '$code • $desig',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.inter(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.darkPrimary),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: AppColors.lightPrimary, borderRadius: BorderRadius.circular(20)),
                      child: Text(
                        'ACTIVE',
                        style: AppTypography.inter(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.darkPrimary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _tile('Dashboard', Remix.home_5_line),
                  _section('HRM & WORKPLACE'),
                  _tile('Attendance', Remix.fingerprint_line),
                  _tile('Request Overtime', Remix.time_line),
                  _tile('Request Leaves', Remix.calendar_event_line),
                  _tile('Expenses & Claims', Remix.money_dollar_circle_line),
                  _tile('Remote Work', Remix.home_5_line),
                  _tile('Salary Slips', Remix.file_list_3_line),
                  _section('SYSTEM'),
                  _tile('Profile', Remix.user_3_line),
                  _tile('Settings', Remix.settings_3_line),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: InkWell(
                onTap: () {
                  Navigator.pop(context);
                  ref.read(authViewModelProvider.notifier).signOut();
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1F2),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Remix.logout_box_r_line, color: Color(0xFFDC2626)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('Logout', style: AppTypography.inter(fontWeight: FontWeight.w800, color: const Color(0xFFDC2626))),
                      ),
                      const Icon(Remix.arrow_right_s_line, color: Color(0xFFDC2626)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 12, 10, 6),
    child: Text(
      title,
      style: AppTypography.inter(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1, color: AppColors.textSecondary),
    ),
  );

  Widget _tile(String title, IconData icon) {
    final active = selected == title;
    return Material(
      color: active ? AppColors.lightPrimary : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: Icon(icon, size: 20, color: active ? AppColors.primary : AppColors.textSecondary),
        title: Text(
          title,
          style: AppTypography.inter(
            fontSize: 14,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            color: active ? AppColors.darkPrimary : AppColors.textPrimary,
          ),
        ),
        onTap: () => onSelect(title),
      ),
    );
  }

  String _text(Map<String, dynamic> map, List<String> keys, String fallback) {
    for (final k in keys) {
      final v = map[k];
      if (v is Map) {
        final n = v['name']?.toString().trim();
        if (n != null && n.isNotEmpty) return n;
      } else if (v != null && v.toString().trim().isNotEmpty) {
        return v.toString().trim();
      }
    }
    return fallback;
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'D';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

class _HomeChatFab extends ConsumerWidget {
  const _HomeChatFab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(devChatUnreadCountProvider).asData?.value ?? 0;

    return AnimatedScale(
      scale: unread > 0 ? 1.04 : 1.0,
      duration: const Duration(milliseconds: 220),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          FloatingActionButton(
            heroTag: 'dev_home_chat_fab',
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 4,
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const DevChatListView()),
              );
              ref.invalidate(devChatUnreadCountProvider);
            },
            child: const Icon(Remix.chat_3_fill, color: Colors.white, size: 24),
          ),
          if (unread > 0)
            Positioned(
              right: -2,
              top: -2,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Container(
                  key: ValueKey(unread),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text(
                    unread > 99 ? '99+' : '$unread',
                    style: AppTypography.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
