import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../data/repositories/dev_repository.dart';

final devActivityProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(devRepositoryProvider).fetchActivity();
});

class DevActivityView extends ConsumerWidget {
  const DevActivityView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(devActivityProvider);
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => ref.refresh(devActivityProvider.future),
      child: state.when(
        loading: () => const AppLoader(),
        error: (err, _) => AppErrorWidget(
          message: err.toString(),
          onRetry: () => ref.invalidate(devActivityProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const AppEmptyState(title: 'No development activity yet');
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final a = items[i];
              return AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${a['action']} · ${a['project']?['name'] ?? 'Project'}', style: AppTypography.semiBold.copyWith(fontSize: 14)),
                    const SizedBox(height: 4),
                    Text(
                      'By ${a['actorLabel'] ?? 'Developer'} · ${a['createdAt'] ?? ''}',
                      style: AppTypography.regular.copyWith(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
