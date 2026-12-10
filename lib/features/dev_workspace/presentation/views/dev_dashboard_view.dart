import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../data/repositories/dev_repository.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';

final devDashboardProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(devRepositoryProvider).fetchDashboardOverview();
});

class DevDashboardView extends ConsumerWidget {
  const DevDashboardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authViewModelProvider).asData?.value;
    final state = ref.watch(devDashboardProvider);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => ref.refresh(devDashboardProvider.future),
      child: state.when(
        loading: () => const AppLoader(),
        error: (err, _) => AppErrorWidget(
          message: err.toString(),
          onRetry: () => ref.invalidate(devDashboardProvider),
        ),
        data: (payload) {
          final dash = payload['dashboard'] as Map<String, dynamic>? ?? {};
          final tasks = (payload['tasks'] as List<Map<String, dynamic>>?) ?? [];
          final activities = (payload['activities'] as List<Map<String, dynamic>>?) ?? [];
          final announcements = (payload['announcements'] as List<Map<String, dynamic>>?) ?? [];

          final pending = tasks.where((t) => t['status'] == 'TODO' || t['status'] == 'PENDING').length;
          final inProgress = tasks.where((t) => t['status'] == 'IN_PROGRESS').length;
          final completed = tasks.where((t) => t['status'] == 'COMPLETED').length;
          final highPriority = tasks.where((t) => t['priority'] == 'HIGH' || t['priority'] == 'CRITICAL').length;
          final overdue = tasks.where((t) {
            final d = DateTime.tryParse(t['dueDate']?.toString() ?? '');
            return d != null && d.isBefore(DateTime.now()) && t['status'] != 'COMPLETED';
          }).length;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome, ${session?.email ?? 'Developer'}',
                      style: AppTypography.bold.copyWith(fontSize: 18, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'QB Suite Development Department · ${session?.role ?? 'EMPLOYEE'}',
                      style: AppTypography.regular.copyWith(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.25,
                children: [
                  _KpiTile(label: 'Assigned Projects', value: '${dash['activeProjects'] ?? dash['totalProjects'] ?? 0}'),
                  _KpiTile(label: 'Total Tasks', value: '${tasks.length}'),
                  _KpiTile(label: 'Pending / To Do', value: '$pending'),
                  _KpiTile(label: 'In Progress', value: '$inProgress'),
                  _KpiTile(label: 'Completed', value: '$completed'),
                  _KpiTile(label: 'Overdue / High Priority', value: '$overdue / $highPriority'),
                ],
              ),
              const SizedBox(height: 16),
              Text('Recent Project Activities', style: AppTypography.semiBold.copyWith(fontSize: 15)),
              const SizedBox(height: 8),
              if (activities.isEmpty)
                const AppCard(child: Text('No recent project activities.'))
              else
                for (final a in activities.take(5))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${a['action']} · ${a['project']?['name'] ?? ''}',
                            style: AppTypography.semiBold.copyWith(fontSize: 13),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'By ${a['actorLabel'] ?? 'Team'}',
                            style: AppTypography.regular.copyWith(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
              const SizedBox(height: 12),
              Text('Recent Announcements', style: AppTypography.semiBold.copyWith(fontSize: 15)),
              const SizedBox(height: 8),
              if (announcements.isEmpty)
                const AppCard(child: Text('No recent announcements.'))
              else
                for (final ann in announcements.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(ann['title']?.toString() ?? 'Announcement', style: AppTypography.semiBold),
                          if (ann['message'] != null || ann['content'] != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              (ann['message'] ?? ann['content']).toString(),
                              style: AppTypography.regular.copyWith(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              label,
              style: AppTypography.medium.copyWith(fontSize: 12, color: AppColors.textSecondary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: AppTypography.bold.copyWith(fontSize: 20, color: AppColors.primary)),
          ),
        ],
      ),
    );
  }
}
