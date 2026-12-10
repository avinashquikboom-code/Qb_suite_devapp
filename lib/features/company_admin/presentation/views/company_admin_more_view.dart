import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../dev_chat/presentation/views/dev_chat_list_view.dart';
import '../../../notifications/presentation/views/notifications_view.dart';
import '../../../workspace/presentation/views/employee_screens.dart';
import 'company_admin_operations_views.dart';

class CompanyAdminMoreView extends ConsumerWidget {
  const CompanyAdminMoreView({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authViewModelProvider).asData?.value;

    bool can(String perm) => session?.hasPermission(perm) ?? true;

    final items = <_MoreItem>[
      if (can('tasks:view'))
        _MoreItem('Tasks', 'Manage & assign project tasks', RemixIcons.task_line,
            () => _open(context, const CompanyAdminTasksView())),
      if (can('issues:view'))
        _MoreItem('Issues & Bugs', 'Review & convert feature requests', RemixIcons.bug_line,
            () => _open(context, const CompanyAdminIssuesView())),
      if (can('attendance:view'))
        _MoreItem('Attendance', 'Present, absent & late records', RemixIcons.calendar_check_line,
            () => _open(context, const CompanyAdminAttendanceView())),
      if (can('work_sessions:view'))
        _MoreItem('Work Sessions', 'Live & paused developer sessions', RemixIcons.timer_line,
            () => _open(context, const CompanyAdminWorkSessionsView())),
      if (can('overtime:view'))
        _MoreItem('Overtime', 'Review & approve overtime requests', RemixIcons.time_line,
            () => _open(context, const CompanyAdminOvertimeView())),
      if (can('chat:access'))
        _MoreItem('Internal Chat', 'Direct, team & project chats', RemixIcons.chat_3_line,
            () => _open(context, const DevChatListView())),
      if (can('files:view'))
        _MoreItem('Shared Files', 'Secure private S3 shared files', RemixIcons.folder_shared_line,
            () => _open(context, const CompanyAdminSharedFilesView())),
      if (can('reports:view'))
        _MoreItem('Company Reports', 'Workload, progress & attendance', RemixIcons.bar_chart_2_line,
            () => _open(context, const CompanyAdminReportsView())),
      _MoreItem('Notifications', 'Alerts & updates', RemixIcons.notification_3_line,
          () => _open(context, const NotificationsView())),
      _MoreItem('Profile & Settings', 'Account, password & chat preferences', RemixIcons.settings_3_line,
          () => _open(context, const AccountSettingsScreen())),
    ];

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      itemCount: items.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index == items.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton.icon(
              onPressed: () => ref.read(authViewModelProvider.notifier).signOut(),
              icon: const Icon(RemixIcons.logout_box_r_line, color: Colors.red),
              label: const Text('Sign Out', style: TextStyle(color: Colors.red)),
            ),
          );
        }
        final item = items[index];
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: ListTile(
            onTap: item.onTap,
            leading: CircleAvatar(
              backgroundColor: AppColors.primary.withValues(alpha: 0.1),
              child: Icon(item.icon, color: AppColors.primary, size: 20),
            ),
            title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            subtitle: Text(item.subtitle, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            trailing: const Icon(RemixIcons.arrow_right_s_line),
          ),
        );
      },
    );
  }
}

class _MoreItem {
  const _MoreItem(this.title, this.subtitle, this.icon, this.onTap);
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
}
