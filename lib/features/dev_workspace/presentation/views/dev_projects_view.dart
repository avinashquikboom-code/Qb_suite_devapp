import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../data/repositories/dev_repository.dart';

class DevProjectsView extends ConsumerStatefulWidget {
  const DevProjectsView({super.key});

  @override
  ConsumerState<DevProjectsView> createState() => _DevProjectsViewState();
}

class _DevProjectsViewState extends ConsumerState<DevProjectsView> {
  bool _loading = true;
  String? _error;
  String _search = '';
  List<Map<String, dynamic>> _projects = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ref.read(devRepositoryProvider).fetchProjects(search: _search);
      if (mounted) setState(() => _projects = rows);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openProjectDetail(int projectId) async {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => FutureBuilder<Map<String, dynamic>>(
        future: ref.read(devRepositoryProvider).fetchProjectDetail(projectId),
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const SizedBox(height: 280, child: AppLoader());
          }
          if (snap.hasError || !snap.hasData) {
            return SizedBox(height: 240, child: Center(child: Text('${snap.error ?? 'Failed to load'}')));
          }
          final p = snap.data!;
          final techs = (p['technologies'] as List?) ?? [];
          final milestones = (p['milestones'] as List?) ?? [];
          final assignments = (p['assignments'] as List?) ?? [];
          final docs = (p['documents'] as List?) ?? [];

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.75,
            maxChildSize: 0.92,
            builder: (_, ctrl) => ListView(
              controller: ctrl,
              padding: const EdgeInsets.all(16),
              children: [
                Text('${p['name']} (${p['code'] ?? ''})', style: AppTypography.bold.copyWith(fontSize: 18)),
                const SizedBox(height: 4),
                Text('Status: ${p['status']} · Progress: ${p['progressPercent'] ?? 0}%', style: AppTypography.medium.copyWith(color: AppColors.primary)),
                if (p['description'] != null) ...[
                  const SizedBox(height: 10),
                  Text(p['description'].toString(), style: AppTypography.regular.copyWith(color: AppColors.textSecondary)),
                ],
                const SizedBox(height: 14),
                Text('Technology Stack (${techs.length})', style: AppTypography.semiBold),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: techs
                      .map((t) => Chip(
                            label: Text('${t['technology']?['name'] ?? t['name'] ?? 'Tech'}', style: const TextStyle(fontSize: 12)),
                            backgroundColor: AppColors.lightPrimary,
                          ))
                      .toList(),
                ),
                const SizedBox(height: 14),
                Text('Team Members (${assignments.length})', style: AppTypography.semiBold),
                for (final a in assignments)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${a['employee']?['firstName'] ?? ''} ${a['employee']?['lastName'] ?? ''}'),
                    subtitle: Text('${a['roleTitle'] ?? 'Developer'} · ${a['allocationPercent'] ?? 100}%'),
                  ),
                const SizedBox(height: 10),
                Text('Milestones (${milestones.length})', style: AppTypography.semiBold),
                for (final m in milestones)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(m['title']?.toString() ?? 'Milestone'),
                    subtitle: Text('${m['status'] ?? 'PENDING'}'),
                  ),
                const SizedBox(height: 10),
                Text('Documents (${docs.length})', style: AppTypography.semiBold),
                for (final d in docs)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(d['title']?.toString() ?? 'Document'),
                    subtitle: Text(d['documentType']?.toString() ?? ''),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: AppSearchBar(
            onChanged: (v) {
              _search = v;
              _load();
            },
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _load,
            child: _loading
                ? const AppLoader()
                : _error != null
                    ? AppErrorWidget(message: _error!, onRetry: _load)
                    : _projects.isEmpty
                        ? const AppEmptyState(title: 'No projects found')
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: _projects.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final p = _projects[i];
                              final progress = (p['progressPercent'] as num?)?.toInt() ?? 0;
                              return InkWell(
                                onTap: () => _openProjectDetail(p['id'] as int),
                                child: AppCard(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(p['name']?.toString() ?? 'Project', style: AppTypography.semiBold.copyWith(fontSize: 15)),
                                      const SizedBox(height: 4),
                                      Text('${p['code'] ?? ''} · ${p['status']} · $progress%', style: AppTypography.regular.copyWith(fontSize: 12, color: AppColors.textSecondary)),
                                      const SizedBox(height: 8),
                                      LinearProgressIndicator(
                                        value: (progress.clamp(0, 100)) / 100.0,
                                        color: AppColors.primary,
                                        backgroundColor: AppColors.lightPrimary,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ),
      ],
    );
  }
}
