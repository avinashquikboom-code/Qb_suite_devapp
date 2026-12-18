import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../data/repositories/dev_repository.dart';
import '../widgets/dev_attachments_section.dart';

const _taskStatuses = [
  'TODO',
  'ASSIGNED',
  'IN_PROGRESS',
  'IN_REVIEW',
  'TESTING',
  'COMPLETED',
  'BLOCKED',
];

const _taskCategories = [
  ('DEVELOPMENT', 'Development'),
  ('BUG_FIX', 'Bug Fix'),
  ('NEW_FEATURE', 'New Feature'),
  ('ENHANCEMENT', 'Enhancement'),
  ('MAINTENANCE', 'Maintenance'),
  ('TESTING', 'Testing'),
  ('DOCUMENTATION', 'Documentation'),
];

const _priorities = ['LOW', 'MEDIUM', 'HIGH', 'CRITICAL'];

class DevTasksView extends ConsumerStatefulWidget {
  const DevTasksView({super.key});

  @override
  ConsumerState<DevTasksView> createState() => _DevTasksViewState();
}

class _DevTasksViewState extends ConsumerState<DevTasksView> {
  String _search = '';
  String _selectedScope = 'ALL';
  String _selectedStatus = '';
  int? _projectId;
  String _sortBy = 'dueDate';
  bool _loading = true;
  int _requestSeq = 0;
  String? _error;
  List<Map<String, dynamic>> _tasks = [];
  List<Map<String, dynamic>> _projects = [];

  static const _scopeChips = <(String, String)>[
    ('ALL', 'All Tasks'),
    ('ASSIGNED_TO_ME', 'Assigned to Me'),
    ('CREATED_BY_ME', 'Created by Me'),
    ('ASSIGNED_BY_ME', 'Assigned by Me'),
    ('TRANSFERRED_BY_ME', 'Transferred by Me'),
    ('TRANSFERRED_TO_ME', 'Transferred to Me'),
    ('OVERDUE', 'Overdue'),
  ];

  static const _statusChips = <(String, String)>[
    ('', 'All Status'),
    ('TODO', 'To Do'),
    ('IN_PROGRESS', 'In Progress'),
    ('IN_REVIEW', 'In Review'),
    ('TESTING', 'Testing'),
    ('COMPLETED', 'Completed'),
    ('BLOCKED', 'Blocked'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final seq = ++_requestSeq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ref.read(devRepositoryProvider).fetchTasks(
              projectId: _projectId,
              status: _selectedStatus,
              search: _search,
              scope: _selectedScope == 'ALL' ? null : _selectedScope,
              sortBy: _sortBy,
            ),
        ref.read(devRepositoryProvider).fetchProjects(),
      ]);
      if (mounted && seq == _requestSeq) {
        setState(() {
          _tasks = results[0];
          _projects = results[1];
        });
      }
    } catch (e) {
      if (mounted && seq == _requestSeq) {
        setState(() => _error = e is AppFailure ? e.message : e.toString());
      }
    } finally {
      if (mounted && seq == _requestSeq) setState(() => _loading = false);
    }
  }

  Future<void> _openCreateTaskSheet() async {
    if (_projects.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No authorized projects available.')),
      );
      return;
    }

    List<Map<String, dynamic>> team = [];
    try {
      team = await ref.read(devRepositoryProvider).fetchTeamMembers();
    } catch (_) {}

    if (!mounted) return;
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _CreateTaskSheet(
        projects: _projects,
        teamMembers: team,
        initialProjectId: _projectId ?? _projects.first['id'] as int,
      ),
    );
    if (created == true) {
      _load();
    }
  }

  String get _selectedProjectName {
    if (_projectId == null) return 'All Projects';
    for (final p in _projects) {
      if (int.tryParse('${p['id']}') == _projectId) {
        return p['name']?.toString() ?? 'Project';
      }
    }
    return 'All Projects';
  }

  String get _sortLabel => switch (_sortBy) {
        'priority' => 'Priority',
        'createdAt' => 'Newest',
        _ => 'Due Date',
      };

  @override
  Widget build(BuildContext context) {
    final hasActiveFilters = _selectedScope != 'ALL' ||
        _selectedStatus.isNotEmpty ||
        _projectId != null;

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'dev_tasks_fab',
        onPressed: _openCreateTaskSheet,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Remix.add_line),
        label: const Text('New Task'),
      ),
      body: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AppSearchBar(
                        onChanged: (v) {
                          _search = v;
                          _load();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    PopupMenuButton<String>(
                      initialValue: _sortBy,
                      onSelected: (v) {
                        setState(() => _sortBy = v);
                        _load();
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                            value: 'dueDate', child: Text('Sort: Due Date')),
                        PopupMenuItem(
                            value: 'priority', child: Text('Sort: Priority')),
                        PopupMenuItem(
                            value: 'createdAt', child: Text('Sort: Newest')),
                      ],
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Remix.arrow_up_down_line,
                                size: 16, color: AppColors.darkPrimary),
                            const SizedBox(width: 5),
                            Text(
                              _sortLabel,
                              style: AppTypography.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _scopeChips.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 7),
                    itemBuilder: (_, i) {
                      final chip = _scopeChips[i];
                      final selected = _selectedScope == chip.$1;
                      return _FilterPill(
                        label: chip.$2,
                        selected: selected,
                        solidGreen: true,
                        onTap: () {
                          setState(() => _selectedScope = chip.$1);
                          _load();
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 32,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      PopupMenuButton<int?>(
                        initialValue: _projectId,
                        onSelected: (v) {
                          setState(() => _projectId = v);
                          _load();
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem<int?>(
                              value: null, child: Text('All Projects')),
                          ..._projects.map((p) => PopupMenuItem<int?>(
                                value: int.tryParse('${p['id']}'),
                                child: Text(
                                    p['name']?.toString() ?? 'Project'),
                              )),
                        ],
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: _projectId != null
                                ? AppColors.lightPrimary
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: _projectId != null
                                  ? AppColors.primary
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Remix.folder_3_line,
                                size: 14,
                                color: _projectId != null
                                    ? AppColors.darkPrimary
                                    : AppColors.textSecondary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _selectedProjectName,
                                style: AppTypography.inter(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: _projectId != null
                                      ? AppColors.darkPrimary
                                      : AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(Remix.arrow_down_s_line,
                                  size: 15, color: AppColors.textSecondary),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      for (final st in _statusChips) ...[
                        _FilterPill(
                          label: st.$2,
                          selected: _selectedStatus == st.$1,
                          solidGreen: false,
                          onTap: () {
                            setState(() => _selectedStatus = st.$1);
                            _load();
                          },
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (hasActiveFilters)
                        InkWell(
                          onTap: () {
                            setState(() {
                              _selectedScope = 'ALL';
                              _selectedStatus = '';
                              _projectId = null;
                            });
                            _load();
                          },
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Center(
                              child: Text(
                                'Reset',
                                style: AppTypography.inter(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: AppLoader())
                : _error != null
                    ? AppErrorWidget(message: _error!, onRetry: _load)
                    : _tasks.isEmpty
                        ? const AppEmptyState(
                            title: 'No tasks found',
                          )
                        : RefreshIndicator(
                            color: AppColors.primary,
                            onRefresh: _load,
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                              itemCount: _tasks.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 10),
                              itemBuilder: (_, i) {
                                final t = _tasks[i];
                                final source =
                                    (t['source'] ?? 'ADMIN_PANEL').toString().toUpperCase();
                                final isAdminSource = source == 'ADMIN_PANEL';
                                final category =
                                    (t['category'] ?? 'DEVELOPMENT').toString().replaceAll('_', ' ');
                                final assignee = t['assignedEmployee'] is Map
                                    ? '${t['assignedEmployee']['firstName'] ?? ''} ${t['assignedEmployee']['lastName'] ?? ''}'
                                        .trim()
                                    : 'Unassigned';
                                final due = (t['dueDate']?.toString() ?? '').split('T').first;

                                return InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () async {
                                    await Navigator.push<void>(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) => DevTaskDetailView(
                                            taskId: int.parse('${t['id']}')),
                                      ),
                                    );
                                    _load();
                                  },
                                  child: AppCard(
                                    child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              t['title']?.toString() ?? 'Task',
                                              style: AppTypography.inter(
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w800),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          _BadgePill(
                                            label: (t['status'] ?? 'TODO')
                                                .toString()
                                                .replaceAll('_', ' '),
                                            bg: AppColors.lightPrimary,
                                            fg: AppColors.darkPrimary,
                                          ),
                                        ],
                                      ),
                                      if (t['description'] != null &&
                                          '${t['description']}'.trim().isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          t['description'].toString(),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.regular.copyWith(
                                              fontSize: 12.5,
                                              color: AppColors.textSecondary),
                                        ),
                                      ],
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [
                                          _BadgePill(
                                            label: t['project']?['name']?.toString() ?? 'Project',
                                            bg: const Color(0xFFF1F5F9),
                                            fg: AppColors.textPrimary,
                                          ),
                                          _BadgePill(
                                            label: isAdminSource
                                                ? 'Admin Panel'
                                                : 'Development App',
                                            bg: isAdminSource
                                                ? const Color(0xFFDBEAFE)
                                                : const Color(0xFFDCFCE7),
                                            fg: isAdminSource
                                                ? const Color(0xFF1D4ED8)
                                                : AppColors.darkPrimary,
                                          ),
                                          _BadgePill(
                                            label: category,
                                            bg: const Color(0xFFF8FAFC),
                                            fg: AppColors.textSecondary,
                                          ),
                                          _BadgePill(
                                            label: t['priority']?.toString() ?? 'MEDIUM',
                                            bg: (t['priority'] == 'HIGH' ||
                                                    t['priority'] == 'CRITICAL')
                                                ? const Color(0xFFFEE2E2)
                                                : const Color(0xFFFEF3C7),
                                            fg: (t['priority'] == 'HIGH' ||
                                                    t['priority'] == 'CRITICAL')
                                                ? AppColors.danger
                                                : const Color(0xFFB45309),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          const Icon(Remix.user_3_line,
                                              size: 13, color: AppColors.textSecondary),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              assignee.isEmpty ? 'Unassigned' : assignee,
                                              style: AppTypography.regular.copyWith(
                                                  fontSize: 12,
                                                  color: AppColors.textSecondary),
                                            ),
                                          ),
                                          if (due.isNotEmpty) ...[
                                            const Icon(Remix.calendar_line,
                                                size: 13,
                                                color: AppColors.textSecondary),
                                            const SizedBox(width: 4),
                                            Text(
                                              due,
                                              style: AppTypography.regular.copyWith(
                                                  fontSize: 12,
                                                  color: AppColors.textSecondary),
                                            ),
                                          ],
                                        ],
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
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.solidGreen,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool solidGreen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? (solidGreen ? AppColors.primary : AppColors.lightPrimary)
        : const Color(0xFFF8FAFC);
    final fg = selected
        ? (solidGreen ? Colors.white : AppColors.darkPrimary)
        : AppColors.textSecondary;
    final border = selected
        ? (solidGreen ? AppColors.primary : AppColors.primary)
        : const Color(0xFFE2E8F0);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: border),
        ),
        child: Center(
          child: Text(
            label,
            style: AppTypography.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

class _BadgePill extends StatelessWidget {
  const _BadgePill({required this.label, required this.bg, required this.fg});
  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        label,
        style: AppTypography.inter(fontSize: 10.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

class _CreateTaskSheet extends ConsumerStatefulWidget {
  const _CreateTaskSheet({
    required this.projects,
    required this.teamMembers,
    required this.initialProjectId,
  });

  final List<Map<String, dynamic>> projects;
  final List<Map<String, dynamic>> teamMembers;
  final int initialProjectId;

  @override
  ConsumerState<_CreateTaskSheet> createState() => _CreateTaskSheetState();
}

class _CreateTaskSheetState extends ConsumerState<_CreateTaskSheet> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _hours = TextEditingController();
  final _notes = TextEditingController();
  late int _projectId = widget.initialProjectId;
  String _category = 'DEVELOPMENT';
  String _priority = 'MEDIUM';
  int? _assigneeId;
  DateTime? _startDate;
  DateTime? _dueDate;
  List<Map<String, dynamic>> _attachments = [];
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _hours.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_title.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Task title is required.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(devRepositoryProvider).createTask(
            projectId: _projectId,
            title: _title.text.trim(),
            description: _desc.text.trim(),
            category: _category,
            priority: _priority,
            assignedEmployeeId: _assigneeId,
            startDate: _startDate?.toIso8601String(),
            dueDate: _dueDate?.toIso8601String(),
            estimatedHours: double.tryParse(_hours.text.trim()),
            notes: _notes.text.trim(),
            attachments: _attachments,
          );
      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Task created successfully.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is AppFailure ? e.message : e.toString()),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          18, 16, 18, MediaQuery.viewInsetsOf(context).bottom + 18),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Create Development Task',
                style: AppTypography.inter(
                    fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            AppDropdown<int>(
              label: 'Project *',
              value: _projectId,
              items: widget.projects
                  .map((p) => DropdownMenuItem(
                      value: p['id'] as int, child: Text(p['name'].toString())))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _projectId = v);
              },
            ),
            const SizedBox(height: 10),
            AppTextField(label: 'Task Title *', controller: _title),
            const SizedBox(height: 10),
            AppTextField(label: 'Description', controller: _desc),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: AppDropdown<String>(
                    label: 'Category',
                    value: _category,
                    items: _taskCategories
                        .map((c) => DropdownMenuItem(value: c.$1, child: Text(c.$2)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _category = v);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppDropdown<String>(
                    label: 'Priority',
                    value: _priority,
                    items: _priorities
                        .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _priority = v);
                    },
                  ),
                ),
              ],
            ),
            if (widget.teamMembers.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<int?>(
                initialValue: _assigneeId,
                decoration: InputDecoration(
                  labelText: 'Assign To (Dev Team)',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                items: [
                  const DropdownMenuItem<int?>(
                      value: null, child: Text('Assign to Myself')),
                  ...widget.teamMembers.map((m) => DropdownMenuItem<int?>(
                        value: int.tryParse('${m['id']}'),
                        child: Text(m['name']?.toString() ?? 'Developer'),
                      )),
                ],
                onChanged: (v) => setState(() => _assigneeId = v),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _startDate ?? DateTime.now(),
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2030),
                      );
                      if (d != null) setState(() => _startDate = d);
                    },
                    icon: const Icon(Remix.calendar_line, size: 16),
                    label: Text(_startDate == null
                        ? 'Start Date'
                        : '${_startDate!.day}/${_startDate!.month}/${_startDate!.year}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _dueDate ?? DateTime.now().add(const Duration(days: 2)),
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2030),
                      );
                      if (d != null) setState(() => _dueDate = d);
                    },
                    icon: const Icon(Remix.calendar_check_line, size: 16),
                    label: Text(_dueDate == null
                        ? 'Due Date'
                        : '${_dueDate!.day}/${_dueDate!.month}/${_dueDate!.year}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AppTextField(
              label: 'Estimated Hours',
              controller: _hours,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 10),
            AppTextField(label: 'Additional Notes', controller: _notes),
            const SizedBox(height: 10),
            DevAttachmentsSection(
              repository: ref.read(devRepositoryProvider),
              attachments: _attachments,
              onChanged: (next) => setState(() => _attachments = next),
            ),
            const SizedBox(height: 14),
            AppButton(
              label: _saving ? 'Creating...' : 'Create Task',
              onPressed: _saving ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class DevTaskDetailView extends ConsumerStatefulWidget {
  const DevTaskDetailView({super.key, required this.taskId});
  final int taskId;

  @override
  ConsumerState<DevTaskDetailView> createState() => _DevTaskDetailViewState();
}

class _DevTaskDetailViewState extends ConsumerState<DevTaskDetailView> {
  final _commentCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _task = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ref.read(devRepositoryProvider).fetchTaskDetail(widget.taskId);
      if (mounted) setState(() => _task = data);
    } catch (e) {
      if (mounted) setState(() => _error = e is AppFailure ? e.message : e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reportIssueFromTask() async {
    final projectId = int.tryParse('${_task['projectId']}');
    if (projectId == null) return;
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final stepsCtrl = TextEditingController();
    String severity = 'MEDIUM';
    String issueType = 'BUG';

    final reported = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            18, 16, 18, MediaQuery.viewInsetsOf(ctx).bottom + 18),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Report Issue for Task',
                  style: AppTypography.inter(
                      fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              AppDropdown<String>(
                label: 'Issue Type',
                value: issueType,
                items: const [
                  DropdownMenuItem(value: 'BUG', child: Text('Bug')),
                  DropdownMenuItem(value: 'TECHNICAL_ISSUE', child: Text('Technical Issue')),
                  DropdownMenuItem(value: 'NEW_FEATURE_REQUEST', child: Text('New Feature Request')),
                  DropdownMenuItem(value: 'ENHANCEMENT_REQUEST', child: Text('Enhancement Request')),
                ],
                onChanged: (v) {
                  if (v != null) issueType = v;
                },
              ),
              const SizedBox(height: 10),
              AppTextField(label: 'Issue Title *', controller: titleCtrl),
              const SizedBox(height: 10),
              AppDropdown<String>(
                label: 'Severity',
                value: severity,
                items: const ['CRITICAL', 'HIGH', 'MEDIUM', 'LOW']
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) severity = v;
                },
              ),
              const SizedBox(height: 10),
              AppTextField(label: 'Description', controller: descCtrl),
              const SizedBox(height: 10),
              AppTextField(label: 'Steps to Reproduce', controller: stepsCtrl),
              const SizedBox(height: 14),
              AppButton(
                label: 'Submit Issue',
                onPressed: () async {
                  if (titleCtrl.text.trim().isEmpty) return;
                  await ref.read(devRepositoryProvider).createIssue(
                        projectId: projectId,
                        relatedTaskId: widget.taskId,
                        issueType: issueType,
                        title: titleCtrl.text.trim(),
                        description: descCtrl.text.trim(),
                        reproductionSteps: stepsCtrl.text.trim(),
                        severity: severity,
                        priority: severity,
                      );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                },
              ),
            ],
          ),
        ),
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      titleCtrl.dispose();
      descCtrl.dispose();
      stepsCtrl.dispose();
    });

    if (reported == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Issue reported and linked to this task.')),
      );
      _load();
    }
  }

  Future<void> _openTransferTaskSheet() async {
    List<Map<String, dynamic>> team = [];
    try {
      team = await ref.read(devRepositoryProvider).fetchTeamMembers();
    } catch (_) {}

    if (!mounted) return;
    if (team.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No eligible developers available.')),
      );
      return;
    }

    final currentAssigneeId = int.tryParse('${_task['assignedEmployeeId']}');
    final eligible = team
        .where((m) => int.tryParse('${m['id']}') != currentAssigneeId)
        .toList();
    if (eligible.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No other developers available to transfer to.')),
      );
      return;
    }

    int selectedDevId = int.parse('${eligible.first['id']}');
    final reasonCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final currentAssigneeName = _task['assignedEmployee'] is Map
        ? '${_task['assignedEmployee']['firstName'] ?? ''} ${_task['assignedEmployee']['lastName'] ?? ''}'
            .trim()
        : 'Unassigned';

    var saving = false;
    final transferred = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
                18, 16, 18, MediaQuery.viewInsetsOf(ctx).bottom + 18),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Transfer Task',
                      style: AppTypography.inter(
                          fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_task['title']?.toString() ?? 'Task',
                            style: AppTypography.inter(
                                fontSize: 14, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(
                          'Project: ${_task['project']?['name'] ?? '—'}  ·  Current: ${currentAssigneeName.isEmpty ? 'Unassigned' : currentAssigneeName}',
                          style: AppTypography.regular.copyWith(
                              fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: selectedDevId,
                    decoration: InputDecoration(
                      labelText: 'Transfer To *',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    items: eligible
                        .map((m) => DropdownMenuItem<int>(
                              value: int.parse('${m['id']}'),
                              child: Text(m['name']?.toString() ?? 'Developer'),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setSheetState(() => selectedDevId = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                      label: 'Transfer Reason *', controller: reasonCtrl),
                  const SizedBox(height: 10),
                  AppTextField(
                      label: 'Additional Notes (optional)',
                      controller: notesCtrl),
                  const SizedBox(height: 14),
                  AppButton(
                    label: saving ? 'Transferring...' : 'Confirm Transfer',
                    onPressed: saving
                        ? null
                        : () async {
                            if (reasonCtrl.text.trim().isEmpty) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                    content:
                                        Text('Transfer reason is required.')),
                              );
                              return;
                            }
                            setSheetState(() => saving = true);
                            try {
                              await ref
                                  .read(devRepositoryProvider)
                                  .transferTask(
                                    widget.taskId,
                                    newAssigneeId: selectedDevId,
                                    reason: reasonCtrl.text.trim(),
                                    notes: notesCtrl.text.trim(),
                                  );
                              if (ctx.mounted) Navigator.pop(ctx, true);
                            } catch (e) {
                              setSheetState(() => saving = false);
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                    content: Text(e is AppFailure
                                        ? e.message
                                        : e.toString()),
                                    backgroundColor: AppColors.danger,
                                  ),
                                );
                              }
                            }
                          },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      reasonCtrl.dispose();
      notesCtrl.dispose();
    });

    if (transferred == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Task transferred successfully.')),
      );
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final comments = (_task['comments'] as List?) ?? const [];
    final reportedIssues = (_task['reportedIssues'] as List?) ?? const [];
    final history = (_task['assignmentHistory'] as List?) ?? const [];
    final relatedIssue = _task['relatedIssue'] is Map
        ? Map<String, dynamic>.from(_task['relatedIssue'] as Map)
        : null;
    final status = _task['status']?.toString() ?? 'TODO';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text('Task Details',
            style: AppTypography.inter(fontSize: 17, fontWeight: FontWeight.w800)),
        actions: [
          if (!_loading && _error == null) ...[
            TextButton.icon(
              onPressed: _openTransferTaskSheet,
              icon: const Icon(Remix.share_forward_line,
                  size: 17, color: AppColors.primary),
              label: const Text('Transfer'),
            ),
            TextButton.icon(
              onPressed: _reportIssueFromTask,
              icon: const Icon(Remix.bug_line, size: 17, color: AppColors.danger),
              label: const Text('Issue',
                  style: TextStyle(color: AppColors.danger)),
            ),
          ],
        ],
      ),
      body: _loading
          ? const Center(child: AppLoader())
          : _error != null
              ? AppErrorWidget(message: _error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_task['title']?.toString() ?? 'Task',
                              style: AppTypography.inter(
                                  fontSize: 17, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _BadgePill(
                                label: _task['project']?['name']?.toString() ?? 'Project',
                                bg: const Color(0xFFF1F5F9),
                                fg: AppColors.textPrimary,
                              ),
                              _BadgePill(
                                label: _task['source'] == 'DEV_APP'
                                    ? 'Development App'
                                    : 'Admin Panel',
                                bg: AppColors.lightPrimary,
                                fg: AppColors.darkPrimary,
                              ),
                              _BadgePill(
                                label: (_task['category'] ?? 'DEVELOPMENT')
                                    .toString()
                                    .replaceAll('_', ' '),
                                bg: const Color(0xFFF8FAFC),
                                fg: AppColors.textSecondary,
                              ),
                            ],
                          ),
                          if (_task['description'] != null) ...[
                            const SizedBox(height: 10),
                            Text(_task['description'].toString(),
                                style: AppTypography.regular.copyWith(
                                    fontSize: 13.5,
                                    color: AppColors.textSecondary)),
                          ],
                          if (_task['notes'] != null &&
                              '${_task['notes']}'.trim().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text('Development Notes: ${_task['notes']}',
                                style: AppTypography.regular.copyWith(fontSize: 13)),
                          ],
                          const SizedBox(height: 12),
                          AppDropdown<String>(
                            label: 'Update Status',
                            value: _taskStatuses.contains(status) ? status : 'TODO',
                            items: _taskStatuses
                                .map((s) => DropdownMenuItem(
                                    value: s,
                                    child: Text(s.replaceAll('_', ' '))))
                                .toList(),
                            onChanged: (v) async {
                              if (v == null) return;
                              await ref
                                  .read(devRepositoryProvider)
                                  .updateTask(widget.taskId, status: v);
                              _load();
                            },
                          ),
                        ],
                      ),
                    ),
                    if (relatedIssue != null) ...[
                      const SizedBox(height: 12),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Converted From Issue #${relatedIssue['id']}',
                                style: AppTypography.inter(
                                    fontSize: 13.5, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 4),
                            Text(
                              '${relatedIssue['title']} (${relatedIssue['status']})',
                              style: AppTypography.regular
                                  .copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (reportedIssues.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text('Reported Issues (${reportedIssues.length})',
                          style: AppTypography.inter(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      for (final iss in reportedIssues)
                        if (iss is Map)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: AppCard(
                              child: Row(
                                children: [
                                  const Icon(Remix.bug_line,
                                      size: 17, color: AppColors.danger),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${iss['title']} · ${iss['status']}',
                                      style: AppTypography.inter(
                                          fontSize: 13, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                    ],
                    if (history.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text('Transfer & Assignment History (${history.length})',
                          style: AppTypography.inter(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      for (final h in history)
                        if (h is Map)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        h['action']?.toString() ?? 'TRANSFERRED',
                                        style: AppTypography.inter(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.darkPrimary),
                                      ),
                                      const Spacer(),
                                      Text(
                                        (h['createdAt']?.toString() ?? '')
                                            .split('T')
                                            .first,
                                        style: AppTypography.regular.copyWith(
                                            fontSize: 11.5,
                                            color: AppColors.textSecondary),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${h['previousAssignee'] != null ? '${h['previousAssignee']['firstName']} ${h['previousAssignee']['lastName']}'.trim() : 'Unassigned'}'
                                    ' → '
                                    '${h['newAssignee'] != null ? '${h['newAssignee']['firstName']} ${h['newAssignee']['lastName']}'.trim() : 'Unassigned'}',
                                    style: AppTypography.inter(
                                        fontSize: 13, fontWeight: FontWeight.w700),
                                  ),
                                  if (h['transferredBy'] is Map)
                                    Text(
                                      'By ${h['transferredBy']['firstName']} ${h['transferredBy']['lastName']}',
                                      style: AppTypography.regular.copyWith(
                                          fontSize: 12,
                                          color: AppColors.textSecondary),
                                    ),
                                  if (h['reason'] != null &&
                                      '${h['reason']}'.trim().isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text(
                                        'Reason: ${h['reason']}',
                                        style: AppTypography.regular
                                            .copyWith(fontSize: 12.5),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                    ],
                    const SizedBox(height: 12),
                    DevAttachmentsSection(
                      repository: ref.read(devRepositoryProvider),
                      attachments: _task['attachments'] is List
                          ? (_task['attachments'] as List)
                              .whereType<Map>()
                              .map((e) => Map<String, dynamic>.from(e))
                              .toList()
                          : const [],
                      onAttachImmediate: (added) async {
                        await ref
                            .read(devRepositoryProvider)
                            .addTaskAttachments(widget.taskId, added);
                        final fresh = await ref
                            .read(devRepositoryProvider)
                            .fetchTaskDetail(widget.taskId);
                        if (mounted) {
                          setState(() {
                            _task = fresh;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Text('Comments (${comments.length})',
                        style: AppTypography.inter(
                            fontSize: 15, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    for (final c in comments)
                      if (c is Map)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c['authorName']?.toString() ?? 'Team',
                                    style: AppTypography.inter(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800)),
                                const SizedBox(height: 3),
                                Text(c['comment']?.toString() ?? '',
                                    style: AppTypography.regular),
                              ],
                            ),
                          ),
                        ),
                    const SizedBox(height: 8),
                    AppTextField(
                      label: 'Add Comment / Development Note',
                      controller: _commentCtrl,
                    ),
                    const SizedBox(height: 8),
                    AppButton(
                      label: 'Post Comment',
                      onPressed: () async {
                        if (_commentCtrl.text.trim().isEmpty) return;
                        await ref
                            .read(devRepositoryProvider)
                            .addTaskComment(widget.taskId, _commentCtrl.text.trim());
                        _commentCtrl.clear();
                        _load();
                      },
                    ),
                  ],
                ),
    );
  }
}
