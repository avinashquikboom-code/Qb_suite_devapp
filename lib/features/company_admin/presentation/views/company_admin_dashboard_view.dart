import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/company_admin_providers.dart';

class CompanyAdminDashboardView extends ConsumerWidget {
  const CompanyAdminDashboardView({super.key, this.onNavigateTab});

  final ValueChanged<int>? onNavigateTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncDash = ref.watch(companyAdminDashboardProvider);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => ref.refresh(companyAdminDashboardProvider.future),
      child: asyncDash.when(
        loading: () => ListView(
          padding: const EdgeInsets.all(16),
          children: List.generate(
            6,
            (_) => Container(
              height: 86,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
            ),
          ),
        ),
        error: (err, _) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            AppErrorWidget(
              message: err.toString(),
              onRetry: () => ref.invalidate(companyAdminDashboardProvider),
            ),
          ],
        ),
        data: (data) {
          final kpis = (data['kpis'] as Map?) ?? const {};
          final projects = (data['projectProgress'] as List?) ?? const [];
          final teams = (data['teamPerformance'] as List?) ?? const [];
          final workload = (data['employeeWorkload'] as List?) ?? const [];
          final approvals = (data['pendingApprovals'] as Map?) ?? const {};
          final deadlines = (data['upcomingDeadlines'] as List?) ?? const [];
          final activities = (data['recentActivities'] as List?) ?? const [];
          final notifications = (data['recentNotifications'] as List?) ?? const [];

          final kpiItems = [
            ('Total Employees', kpis['totalEmployees'] ?? 0, RemixIcons.group_line, 1),
            ('Active Employees', kpis['activeEmployees'] ?? 0, RemixIcons.user_follow_line, 1),
            ('Total Teams', kpis['totalTeams'] ?? 0, RemixIcons.team_line, 2),
            ('Active Projects', kpis['activeProjects'] ?? 0, RemixIcons.folder_3_line, 3),
            ('Pending Tasks', kpis['pendingTasks'] ?? 0, RemixIcons.time_line, 4),
            ('In Progress', kpis['inProgressTasks'] ?? 0, RemixIcons.loader_4_line, 4),
            ('Completed', kpis['completedTasks'] ?? 0, RemixIcons.checkbox_circle_line, 4),
            ('Open Issues', kpis['openIssues'] ?? 0, RemixIcons.bug_line, 4),
            ('Overdue Tasks', kpis['overdueTasks'] ?? 0, RemixIcons.alarm_warning_line, 4),
          ];

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              // 9 KPI Cards
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: kpiItems.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.05,
                ),
                itemBuilder: (context, idx) {
                  final item = kpiItems[idx];
                  final isAlert = item.$1 == 'Overdue Tasks' && (item.$2 as num) > 0;
                  return InkWell(
                    onTap: () => onNavigateTab?.call(item.$4),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isAlert ? Colors.red.shade200 : AppColors.border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Icon(
                            item.$3,
                            size: 18,
                            color: isAlert ? Colors.red.shade600 : AppColors.primary,
                          ),
                          Text(
                            '${item.$2}',
                            style: AppTypography.bold.copyWith(
                              fontSize: 20,
                              color: isAlert ? Colors.red.shade700 : AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            item.$1,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.regular.copyWith(
                              fontSize: 10.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),

              _SectionCard(
                title: 'Project Progress',
                emptyLabel: 'No active projects yet.',
                isEmpty: projects.isEmpty,
                children: projects.map((p) {
                  final m = p as Map;
                  final pct = ((m['progressPercent'] ?? 0) as num).toDouble().clamp(0, 100);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${m['name'] ?? ''} (${m['code'] ?? ''})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                            ),
                            Text(
                              '${pct.toInt()}%',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        LinearProgressIndicator(
                          value: pct / 100,
                          backgroundColor: AppColors.background,
                          color: AppColors.primary,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),

              _SectionCard(
                title: 'Team Performance',
                emptyLabel: 'No teams configured yet.',
                isEmpty: teams.isEmpty,
                children: teams.map((t) {
                  final m = t as Map;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                      child: Icon(RemixIcons.team_line, size: 16, color: AppColors.primary),
                    ),
                    title: Text(
                      '${m['name'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    subtitle: Text(
                      'Lead: ${m['leaderName'] ?? '—'} · ${m['memberCount'] ?? 0} members',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    trailing: Text(
                      '${m['projectCount'] ?? 0} proj',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  );
                }).toList(),
              ),

              _SectionCard(
                title: 'Employee Workload',
                emptyLabel: 'No active employee workload records.',
                isEmpty: workload.isEmpty,
                children: workload.map((e) {
                  final m = e as Map;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${m['name'] ?? ''}',
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                              Text(
                                '${m['designation'] ?? '—'} · ${m['openTaskCount'] ?? 0} open tasks',
                                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${m['allocationPercent'] ?? 0}%',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),

              _SectionCard(
                title: 'Pending Approvals',
                emptyLabel: 'No pending overtime or project approvals.',
                isEmpty:
                    ((approvals['overtime'] as List?)?.isEmpty ?? true) &&
                    ((approvals['projects'] as List?)?.isEmpty ?? true),
                children: [
                  ...((approvals['overtime'] as List?) ?? const []).map((ot) {
                    final m = ot as Map;
                    final emp = m['employee'] as Map?;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(RemixIcons.time_line, size: 18, color: Colors.orange),
                      title: Text(
                        'OT: ${emp?['firstName'] ?? ''} ${emp?['lastName'] ?? ''}'.trim(),
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text('${m['reason'] ?? 'Overtime request'}', maxLines: 1),
                    );
                  }),
                  ...((approvals['projects'] as List?) ?? const []).map((pr) {
                    final m = pr as Map;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(RemixIcons.folder_add_line, size: 18, color: AppColors.primary),
                      title: Text(
                        'Project: ${m['name'] ?? ''}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text('Code: ${m['code'] ?? ''} · Pending Approval'),
                    );
                  }),
                ],
              ),

              _SectionCard(
                title: 'Upcoming Deadlines (Next 7 Days)',
                emptyLabel: 'No upcoming project deadlines.',
                isEmpty: deadlines.isEmpty,
                children: deadlines.map((d) {
                  final m = d as Map;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(RemixIcons.calendar_event_line, size: 18, color: Colors.deepOrange),
                    title: Text('${m['name'] ?? ''}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    subtitle: Text('Due: ${'${m['expectedEndDate'] ?? ''}'.split('T').first} · ${m['progressPercent'] ?? 0}%'),
                  );
                }).toList(),
              ),

              _SectionCard(
                title: 'Recent Activities',
                emptyLabel: 'No recent project activities.',
                isEmpty: activities.isEmpty,
                children: activities.take(6).map((a) {
                  final m = a as Map;
                  final proj = m['project'] as Map?;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(RemixIcons.history_line, size: 17, color: AppColors.textSecondary),
                    title: Text('${m['action'] ?? ''}'.replaceAll('_', ' '), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    subtitle: Text('${proj?['name'] ?? 'Project'} · ${m['actorLabel'] ?? ''}'),
                  );
                }).toList(),
              ),

              _SectionCard(
                title: 'Recent Notifications',
                emptyLabel: 'No recent notifications.',
                isEmpty: notifications.isEmpty,
                children: notifications.take(5).map((n) {
                  final m = n as Map;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(RemixIcons.notification_3_line, size: 17, color: AppColors.primary),
                    title: Text('${m['title'] ?? ''}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    subtitle: Text('${m['body'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.emptyLabel,
    required this.isEmpty,
    required this.children,
  });

  final String title;
  final String emptyLabel;
  final bool isEmpty;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTypography.bold.copyWith(fontSize: 15),
          ),
          const SizedBox(height: 10),
          if (isEmpty)
            Text(emptyLabel, style: TextStyle(fontSize: 12, color: AppColors.textSecondary))
          else
            ...children,
        ],
      ),
    );
  }
}
