import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../data/repositories/dev_repository.dart';

const _taskStatuses = [
  'TODO',
  'IN_PROGRESS',
  'IN_REVIEW',
  'TESTING',
  'COMPLETED',
  'BLOCKED',
];

class DevTasksView extends ConsumerStatefulWidget {
  const DevTasksView({super.key});

  @override
  ConsumerState<DevTasksView> createState() => _DevTasksViewState();
}

class _DevTasksViewState extends ConsumerState<DevTasksView> {
  String _search = '';
  String _status = '';
  String _priority = '';
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _tasks = [];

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
      final rows = await ref.read(devRepositoryProvider).fetchTasks(
        status: _status,
        priority: _priority,
        search: _search,
      );
      if (mounted) setState(() => _tasks = rows);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openTaskSheet(Map<String, dynamic> task) async {
    String selectedStatus = task['status']?.toString() ?? 'TODO';
    final commentCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(task['title']?.toString() ?? 'Task', style: AppTypography.bold.copyWith(fontSize: 17)),
              const SizedBox(height: 6),
              if (task['description'] != null)
                Text(task['description'].toString(), style: AppTypography.regular.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              AppDropdown<String>(
                label: 'Task Status',
                value: _taskStatuses.contains(selectedStatus) ? selectedStatus : 'TODO',
                items: _taskStatuses.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                onChanged: (v) async {
                  if (v == null) return;
                  await ref.read(devRepositoryProvider).updateTask(task['id'] as int, status: v);
                  if (ctx.mounted) Navigator.pop(ctx);
                  _load();
                },
              ),
              const SizedBox(height: 12),
              AppTextField(label: 'Add Development Note / Comment', controller: commentCtrl),
              const SizedBox(height: 10),
              AppButton(
                label: 'Post Comment',
                onPressed: () async {
                  if (commentCtrl.text.trim().isEmpty) return;
                  await ref.read(devRepositoryProvider).addTaskComment(task['id'] as int, commentCtrl.text.trim());
                  if (ctx.mounted) Navigator.pop(ctx);
                  _load();
                },
              ),
            ],
          ),
        ),
      ),
    );
    commentCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              AppSearchBar(
                onChanged: (v) {
                  _search = v;
                  _load();
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: AppDropdown<String>(
                      label: 'Status',
                      value: _status,
                      items: [
                        const DropdownMenuItem(value: '', child: Text('All Statuses')),
                        ..._taskStatuses.map((s) => DropdownMenuItem(value: s, child: Text(s))),
                      ],
                      onChanged: (v) {
                        _status = v ?? '';
                        _load();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppDropdown<String>(
                      label: 'Priority',
                      value: _priority,
                      items: const [
                        DropdownMenuItem(value: '', child: Text('All Priorities')),
                        DropdownMenuItem(value: 'CRITICAL', child: Text('Critical')),
                        DropdownMenuItem(value: 'HIGH', child: Text('High')),
                        DropdownMenuItem(value: 'MEDIUM', child: Text('Medium')),
                        DropdownMenuItem(value: 'LOW', child: Text('Low')),
                      ],
                      onChanged: (v) {
                        _priority = v ?? '';
                        _load();
                      },
                    ),
                  ),
                ],
              ),
            ],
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
                    : _tasks.isEmpty
                        ? const AppEmptyState(title: 'No assigned tasks found')
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: _tasks.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final t = _tasks[i];
                              return InkWell(
                                onTap: () => _openTaskSheet(t),
                                child: AppCard(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(t['title']?.toString() ?? 'Task', style: AppTypography.semiBold.copyWith(fontSize: 15)),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${t['project']?['name'] ?? 'Project'} · ${t['status']} · ${t['priority'] ?? 'MEDIUM'}',
                                        style: AppTypography.regular.copyWith(fontSize: 12, color: AppColors.textSecondary),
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
