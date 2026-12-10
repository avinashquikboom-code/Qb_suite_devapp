import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/company_admin_providers.dart';

class CompanyAdminEmployeesView extends ConsumerStatefulWidget {
  const CompanyAdminEmployeesView({super.key});

  @override
  ConsumerState<CompanyAdminEmployeesView> createState() =>
      _CompanyAdminEmployeesViewState();
}

class _CompanyAdminEmployeesViewState
    extends ConsumerState<CompanyAdminEmployeesView> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _employees = [];
  List<Map<String, dynamic>> _departments = [];
  int? _departmentId;
  String _status = 'ACTIVE';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(companyAdminRepositoryProvider);
      final results = await Future.wait([
        repo.listEmployees(
          search: _searchCtrl.text,
          departmentId: _departmentId,
          status: _status,
          limit: 50,
        ),
        repo.getDepartments(),
      ]);
      final empRes = results[0] as Map<String, dynamic>;
      final items = (empRes['items'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (mounted) {
        setState(() {
          _employees = items;
          _departments = results[1] as List<Map<String, dynamic>>;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  void _openDetails(int employeeId) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => _EmployeeDetailPage(employeeId: employeeId),
      ),
    ).then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Column(
            children: [
              TextField(
                controller: _searchCtrl,
                onSubmitted: (_) => _load(),
                decoration: InputDecoration(
                  hintText: 'Search by name, employee ID, email, designation...',
                  prefixIcon: const Icon(RemixIcons.search_line, size: 18),
                  suffixIcon: IconButton(
                    icon: const Icon(RemixIcons.arrow_right_line, size: 18),
                    onPressed: _load,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final st in ['ACTIVE', 'INACTIVE', 'ALL'])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(st),
                          selected: _status == st,
                          onSelected: (_) {
                            setState(() => _status = st);
                            _load();
                          },
                        ),
                      ),
                    if (_departments.isNotEmpty)
                      DropdownButton<int?>(
                        value: _departmentId,
                        hint: const Text('All Departments', style: TextStyle(fontSize: 12)),
                        underline: const SizedBox.shrink(),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('All Departments', style: TextStyle(fontSize: 12)),
                          ),
                          ..._departments.map(
                            (d) => DropdownMenuItem<int?>(
                              value: d['id'] as int?,
                              child: Text('${d['name']}', style: const TextStyle(fontSize: 12)),
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          setState(() => _departmentId = v);
                          _load();
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _load,
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? AppErrorWidget(
                        message: _error!,
                        onRetry: _load,
                      )
                    : _employees.isEmpty
                        ? const AppEmptyState(title: 'No employees found')
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: _employees.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final e = _employees[i];
                              final dept = (e['department'] as Map?)?['name'] ?? '—';
                              final desig = (e['designation'] as Map?)?['name'] ?? '—';
                              final alloc = e['totalAllocationPercent'] ?? 0;
                              return InkWell(
                                onTap: () => _openDetails(e['id'] as int),
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 22,
                                        backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                                        child: Text(
                                          '${e['name'] ?? 'E'}'
                                              .trim()
                                              .split(' ')
                                              .take(2)
                                              .map((s) => s.isNotEmpty ? s[0] : '')
                                              .join()
                                              .toUpperCase(),
                                          style: TextStyle(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${e['name'] ?? ''}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14,
                                              ),
                                            ),
                                            Text(
                                              '${e['employeeCode'] ?? ''} · $desig · $dept',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            '$alloc%',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                          Text(
                                            '${e['status'] ?? ''}',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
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
    );
  }
}

class _EmployeeDetailPage extends ConsumerStatefulWidget {
  const _EmployeeDetailPage({required this.employeeId});
  final int employeeId;

  @override
  ConsumerState<_EmployeeDetailPage> createState() => _EmployeeDetailPageState();
}

class _EmployeeDetailPageState extends ConsumerState<_EmployeeDetailPage> {
  bool _loading = true;
  Map<String, dynamic>? _emp;
  String? _error;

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
      final data = await ref
          .read(companyAdminRepositoryProvider)
          .getEmployeeDetails(widget.employeeId);
      if (mounted) setState(() => _emp = data);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _assignToTeam() async {
    final repo = ref.read(companyAdminRepositoryProvider);
    final res = await repo.listTeams(status: 'ACTIVE');
    final teams = (res['items'] as List? ?? []).whereType<Map>().toList();
    if (!mounted || teams.isEmpty) return;
    int selectedId = teams.first['id'] as int;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Assign to Team'),
          content: DropdownButtonFormField<int>(
            initialValue: selectedId,
            items: teams
                .map((t) => DropdownMenuItem<int>(
                      value: t['id'] as int,
                      child: Text('${t['name']}'),
                    ))
                .toList(),
            onChanged: (v) => setS(() => selectedId = v ?? selectedId),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Assign')),
          ],
        ),
      ),
    );
    if (ok == true) {
      try {
        await repo.addTeamMember(selectedId, widget.employeeId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Employee assigned to team')),
          );
        }
        await _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
        }
      }
    }
  }

  Future<void> _assignToProject() async {
    final repo = ref.read(companyAdminRepositoryProvider);
    final res = await repo.listProjects(limit: 50);
    final projects = (res['items'] as List? ?? []).whereType<Map>().toList();
    if (!mounted || projects.isEmpty) return;
    int selectedId = projects.first['id'] as int;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Assign to Project'),
          content: DropdownButtonFormField<int>(
            initialValue: selectedId,
            items: projects
                .map((p) => DropdownMenuItem<int>(
                      value: p['id'] as int,
                      child: Text('${p['name']} (${p['code']})'),
                    ))
                .toList(),
            onChanged: (v) => setS(() => selectedId = v ?? selectedId),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Assign')),
          ],
        ),
      ),
    );
    if (ok == true) {
      try {
        await repo.bulkAssignEmployees(selectedId, employeeIds: [widget.employeeId]);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Employee assigned to project')),
          );
        }
        await _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppAppBar(
        title: _emp?['name']?.toString() ?? 'Employee Details',
        onBack: () => Navigator.pop(context),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? AppErrorWidget(message: _error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${_emp!['name']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text('${_emp!['employeeCode'] ?? ''} · ${(_emp!['designation'] as Map?)?['name'] ?? '—'} · ${(_emp!['department'] as Map?)?['name'] ?? '—'}'),
                          const SizedBox(height: 4),
                          Text('${_emp!['email'] ?? ''}', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _assignToTeam,
                                  icon: const Icon(RemixIcons.team_line, size: 16),
                                  label: const Text('Assign Team'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _assignToProject,
                                  icon: const Icon(RemixIcons.folder_add_line, size: 16),
                                  label: const Text('Assign Project'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _DetailBox(
                      title: 'Assigned Projects (${(_emp!['assignedProjects'] as List? ?? []).length})',
                      items: (_emp!['assignedProjects'] as List? ?? [])
                          .map((a) => '${(a['project'] as Map?)?['name'] ?? ''} · ${a['roleName'] ?? ''} (${a['allocationPercent'] ?? 0}%)')
                          .toList(),
                    ),
                    _DetailBox(
                      title: 'Assigned Tasks (${(_emp!['assignedTasks'] as List? ?? []).length})',
                      items: (_emp!['assignedTasks'] as List? ?? [])
                          .map((t) => '${t['title']} · ${t['status']}')
                          .toList(),
                    ),
                    _DetailBox(
                      title: 'Attendance (Last 30 Days)',
                      items: [
                        'Present: ${(_emp!['attendanceSummary'] as Map?)?['present'] ?? 0} · Late: ${(_emp!['attendanceSummary'] as Map?)?['late'] ?? 0} · Absent: ${(_emp!['attendanceSummary'] as Map?)?['absent'] ?? 0}',
                      ],
                    ),
                    _DetailBox(
                      title: 'Recent Work Sessions (${(_emp!['workSessions'] as List? ?? []).length})',
                      items: (_emp!['workSessions'] as List? ?? [])
                          .map((w) => '${(w['project'] as Map?)?['name'] ?? 'General'} · ${w['status']} · ${w['totalWorkSeconds'] ?? 0}s')
                          .toList(),
                    ),
                  ],
                ),
    );
  }
}

class _DetailBox extends StatelessWidget {
  const _DetailBox({required this.title, required this.items});
  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Text('None', style: TextStyle(fontSize: 12, color: AppColors.textSecondary))
          else
            ...items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $item', style: const TextStyle(fontSize: 12.5)),
              ),
            ),
        ],
      ),
    );
  }
}
