import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../data/repositories/dev_repository.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../notifications/presentation/views/notifications_view.dart';
import '../../../workspace/presentation/providers/production_providers.dart';
import '../../../workspace/presentation/views/production_pages.dart';
import 'dev_work_session_card.dart';

final devDashboardProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(devRepositoryProvider).fetchDashboardOverview(),
  retry: (_, _) => null,
);

class DevDashboardView extends ConsumerWidget {
  const DevDashboardView({super.key, this.onOpenDrawer});
  final VoidCallback? onOpenDrawer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authViewModelProvider).asData?.value;
    final profile = ref.watch(employeeProfileProvider).asData?.value ?? const <String, dynamic>{};
    final attendance = ref.watch(attendanceProvider);
    final state = ref.watch(devDashboardProvider);

    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good Morning,'
        : hour < 17
        ? 'Good Afternoon,'
        : 'Good Evening,';
    final name = (profile['name'] ?? profile['fullName'] ?? session?.email ?? 'Developer').toString();
    final code = (profile['employeeCode'] ?? profile['code'] ?? session?.employeeId ?? '').toString();

    return Column(
      children: [
        Material(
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
                  child: const Icon(Remix.building_2_fill, color: Colors.white, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        AppConfig.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.inter(fontSize: 16, fontWeight: FontWeight.w800, height: 1.1),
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
                  tooltip: 'Notifications',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => const NotificationsView()),
                  ),
                  icon: const Icon(Remix.notification_3_line, color: AppColors.textPrimary, size: 24),
                ),
                if (onOpenDrawer != null)
                  IconButton(
                    tooltip: 'Open Menu',
                    onPressed: onOpenDrawer,
                    icon: const Icon(Remix.menu_line, color: AppColors.textPrimary, size: 24),
                  ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () {
              ref.invalidate(attendanceProvider);
              ref.invalidate(currentWorkSessionProvider);
              return ref.refresh(devDashboardProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            greeting,
                            style: AppTypography.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (code.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.lightPrimary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          code,
                          style: AppTypography.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.darkPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                attendance.when(
                  loading: () => const _AttendanceSkeletonCard(),
                  error: (_, _) => const SizedBox.shrink(),
                  data: (status) => ProductionAttendanceCard(status: status),
                ),
                const SizedBox(height: 12),
                const DevWorkSessionCard(),
                const SizedBox(height: 16),
                state.when(
                  loading: () => const _DashboardSkeleton(),
                  error: (err, _) => AppErrorWidget(
                    message: err.toString(),
                    onRetry: () => ref.invalidate(devDashboardProvider),
                  ),
                  data: (payload) {
                    final dash = payload['dashboard'] as Map<String, dynamic>? ?? {};
                    final tasks = (payload['tasks'] as List<Map<String, dynamic>>?) ?? [];
                    final activities = (payload['activities'] as List<Map<String, dynamic>>?) ?? [];
                    final announcements = (payload['announcements'] as List<Map<String, dynamic>>?) ?? [];

                    final assignedProjects = dash['assignedProjects'] ?? dash['activeProjects'] ?? dash['totalProjects'] ?? 0;
                    final totalTasks = dash['totalTasks'] ?? tasks.length;
                    final pending = dash['pendingTasks'] ?? tasks.where((t) => t['status'] == 'TODO' || t['status'] == 'PENDING').length;
                    final inProgress = dash['inProgressTasks'] ?? tasks.where((t) => t['status'] == 'IN_PROGRESS').length;
                    final completed = dash['completedTasks'] ?? tasks.where((t) => t['status'] == 'COMPLETED').length;
                    final highPriority = dash['highPriorityTasks'] ?? tasks.where((t) => t['priority'] == 'HIGH' || t['priority'] == 'CRITICAL').length;
                    final overdue = dash['overdueTasks'] ?? tasks.where((t) {
                      final d = DateTime.tryParse(t['dueDate']?.toString() ?? '');
                      return d != null && d.isBefore(DateTime.now()) && t['status'] != 'COMPLETED';
                    }).length;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Workspace Overview',
                              style: AppTypography.inter(
                                  fontSize: 15, fontWeight: FontWeight.w800),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.lightPrimary,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'DEV TEAM',
                                style: AppTypography.inter(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.darkPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1.48,
                          children: [
                            _KpiTile(
                              label: 'Assigned Projects',
                              value: '$assignedProjects',
                              icon: Remix.folder_3_line,
                              accent: AppColors.primary,
                            ),
                            _KpiTile(
                              label: 'Total Tasks',
                              value: '$totalTasks',
                              icon: Remix.task_line,
                              accent: const Color(0xFF2563EB),
                            ),
                            _KpiTile(
                              label: 'Pending / To Do',
                              value: '$pending',
                              icon: Remix.time_line,
                              accent: const Color(0xFFD97706),
                            ),
                            _KpiTile(
                              label: 'In Progress',
                              value: '$inProgress',
                              icon: Remix.loader_4_line,
                              accent: const Color(0xFF7C3AED),
                            ),
                            _KpiTile(
                              label: 'Completed',
                              value: '$completed',
                              icon: Remix.checkbox_circle_line,
                              accent: AppColors.darkPrimary,
                            ),
                            _KpiTile(
                              label: 'Overdue / High',
                              value: '$overdue / $highPriority',
                              icon: Remix.alarm_warning_line,
                              accent: AppColors.danger,
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        _SectionHeader(
                          title: 'Recent Project Activities',
                          count: activities.length,
                          icon: Remix.pulse_line,
                        ),
                        const SizedBox(height: 8),
                        if (activities.isEmpty)
                          _emptySectionCard(
                            icon: Remix.history_line,
                            text: 'No recent project activities yet.',
                          )
                        else
                          for (final a in activities.take(5))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _softBox(
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: AppColors.lightPrimary,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(Remix.git_commit_line,
                                          size: 17,
                                          color: AppColors.darkPrimary),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${a['action'] ?? 'Update'} · ${a['project']?['name'] ?? 'Workspace'}',
                                            style: AppTypography.inter(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'By ${a['actorLabel'] ?? 'Team'}',
                                            style: AppTypography.regular
                                                .copyWith(
                                                    fontSize: 12,
                                                    color: AppColors
                                                        .textSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        const SizedBox(height: 14),
                        _SectionHeader(
                          title: 'Recent Announcements',
                          count: announcements.length,
                          icon: Remix.megaphone_line,
                        ),
                        const SizedBox(height: 8),
                        if (announcements.isEmpty)
                          _emptySectionCard(
                            icon: Remix.megaphone_line,
                            text: 'No recent announcements.',
                          )
                        else
                          for (final ann in announcements.take(3))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _softBox(
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(Remix.megaphone_line,
                                          size: 17, color: Color(0xFFD97706)),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            ann['title']?.toString() ??
                                                'Announcement',
                                            style: AppTypography.inter(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700),
                                          ),
                                          if (ann['message'] != null ||
                                              ann['content'] != null) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              (ann['message'] ?? ann['content'])
                                                  .toString(),
                                              style: AppTypography.regular
                                                  .copyWith(
                                                      fontSize: 12,
                                                      color: AppColors
                                                          .textSecondary),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _softBox({required Widget child}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border),
    ),
    child: child,
  );
}

Widget _emptySectionCard({required IconData icon, required String text}) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border),
    ),
    child: Row(
      children: [
        Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: AppTypography.regular
                .copyWith(fontSize: 13, color: AppColors.textSecondary),
          ),
        ),
      ],
    ),
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.count,
    required this.icon,
  });

  final String title;
  final int count;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 17, color: AppColors.darkPrimary),
        const SizedBox(width: 6),
        Text(
          title,
          style: AppTypography.inter(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const Spacer(),
        if (count > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: AppTypography.inter(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 16, color: accent),
              ),
              const Spacer(),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: AppTypography.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          Text(
            label,
            style: AppTypography.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _ShimmerBox extends StatefulWidget {
  const _ShimmerBox({
    this.width = double.infinity,
    required this.height,
    this.radius = 8,
  });

  final double width;
  final double height;
  final double radius;

  @override
  State<_ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<_ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 0.9).animate(_controller),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: const Color(0xFFE2E8F0),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

class _AttendanceSkeletonCard extends StatelessWidget {
  const _AttendanceSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _ShimmerBox(width: 110, height: 14),
              Spacer(),
              _ShimmerBox(width: 72, height: 24, radius: 999),
            ],
          ),
          SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _ShimmerBox(height: 44, radius: 12)),
              SizedBox(width: 10),
              Expanded(child: _ShimmerBox(height: 44, radius: 12)),
            ],
          ),
          SizedBox(height: 12),
          _ShimmerBox(height: 46, radius: 14),
        ],
      ),
    );
  }
}

class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.4,
          children: List.generate(
            6,
            (_) => Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _ShimmerBox(width: 44, height: 22),
                  SizedBox(height: 8),
                  _ShimmerBox(width: 96, height: 12),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const _ShimmerBox(width: 170, height: 16),
        const SizedBox(height: 10),
        for (var i = 0; i < 2; i++) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ShimmerBox(width: 180, height: 14),
                SizedBox(height: 6),
                _ShimmerBox(width: 110, height: 12),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
