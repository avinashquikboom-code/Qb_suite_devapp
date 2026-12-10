import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/company_admin_providers.dart';

class CompanyAdminProjectsView extends ConsumerStatefulWidget {
  const CompanyAdminProjectsView({super.key});

  @override
  ConsumerState<CompanyAdminProjectsView> createState() =>
      _CompanyAdminProjectsViewState();
}

class _CompanyAdminProjectsViewState
    extends ConsumerState<CompanyAdminProjectsView> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _projects = [];
  String _status = 'ALL';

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
      final res = await ref.read(companyAdminRepositoryProvider).listProjects(
            search: _searchCtrl.text,
            status: _status,
            limit: 50,
          );
      final items = (res['items'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (mounted) {
        setState(() {
          _projects = items;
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

  Future<void> _openCreateProject() async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Project'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Project Name *')),
              TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Project Code *')),
              TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty || codeCtrl.text.trim().isEmpty) return;
              try {
                await ref.read(companyAdminRepositoryProvider).createProject({
                  'name': nameCtrl.text.trim(),
                  'code': codeCtrl.text.trim().toUpperCase(),
                  'description': descCtrl.text.trim(),
                  'status': 'ACTIVE',
                });
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('$e')));
                }
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    codeCtrl.dispose();
    descCtrl.dispose();
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onSubmitted: (_) => _load(),
                      decoration: InputDecoration(
                        hintText: 'Search projects...',
                        prefixIcon: const Icon(RemixIcons.search_line, size: 18),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _openCreateProject,
                    icon: const Icon(RemixIcons.add_line, size: 18),
                    label: const Text('New Project'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final st in ['ALL', 'ACTIVE', 'PLANNING', 'ON_HOLD', 'COMPLETED', 'DELAYED'])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(st.replaceAll('_', ' ')),
                          selected: _status == st,
                          onSelected: (_) {
                            setState(() => _status = st);
                            _load();
                          },
                        ),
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
                    ? AppErrorWidget(message: _error!, onRetry: _load)
                    : _projects.isEmpty
                        ? const AppEmptyState(title: 'No projects found')
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: _projects.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final p = _projects[i];
                              final pct = ((p['progressPercent'] ?? 0) as num).toDouble().clamp(0, 100);
                              final counts = (p['_count'] as Map?) ?? const {};
                              return InkWell(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => _CompanyAdminProjectDetailPage(projectId: p['id'] as int),
                                    ),
                                  ).then((_) => _load());
                                },
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${p['name'] ?? ''}',
                                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: AppColors.primary.withValues(alpha: 0.1),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              '${p['status'] ?? ''}',
                                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.primary),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${p['code'] ?? ''} · ${counts['assignments'] ?? 0} resources · ${counts['projectTeams'] ?? 0} teams · ${counts['tasks'] ?? 0} tasks',
                                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                      ),
                                      const SizedBox(height: 8),
                                      LinearProgressIndicator(
                                        value: pct / 100,
                                        backgroundColor: AppColors.background,
                                        color: AppColors.primary,
                                        minHeight: 6,
                                        borderRadius: BorderRadius.circular(4),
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

class _CompanyAdminProjectDetailPage extends ConsumerStatefulWidget {
  const _CompanyAdminProjectDetailPage({required this.projectId});
  final int projectId;

  @override
  ConsumerState<_CompanyAdminProjectDetailPage> createState() =>
      _CompanyAdminProjectDetailPageState();
}

class _CompanyAdminProjectDetailPageState
    extends ConsumerState<_CompanyAdminProjectDetailPage> {
  bool _loading = true;
  Map<String, dynamic>? _project;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await ref.read(companyAdminRepositoryProvider).getProject(widget.projectId);
      if (mounted) setState(() => _project = data);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _assignTeams() async {
    final repo = ref.read(companyAdminRepositoryProvider);
    final res = await repo.listTeams(status: 'ACTIVE', limit: 100);
    final teams = (res['items'] as List? ?? []).whereType<Map>().toList();
    if (!mounted || teams.isEmpty) return;
    final selected = <int>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Assign Teams to Project'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: teams.map((t) {
                final id = t['id'] as int;
                return CheckboxListTile(
                  dense: true,
                  value: selected.contains(id),
                  title: Text('${t['name']}'),
                  subtitle: Text('${t['memberCount'] ?? 0} members'),
                  onChanged: (v) => setS(() => v == true ? selected.add(id) : selected.remove(id)),
                );
              }).toList(),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Assign')),
          ],
        ),
      ),
    );
    if (ok == true && selected.isNotEmpty) {
      await repo.assignTeamsToProject(widget.projectId, selected.toList());
      _load();
    }
  }

  Future<void> _assignEmployees() async {
    final repo = ref.read(companyAdminRepositoryProvider);
    final res = await repo.listEmployees(status: 'ACTIVE', limit: 100);
    final emps = (res['items'] as List? ?? []).whereType<Map>().toList();
    if (!mounted || emps.isEmpty) return;
    final selected = <int>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Assign Employees to Project'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: emps.map((e) {
                final id = e['id'] as int;
                return CheckboxListTile(
                  dense: true,
                  value: selected.contains(id),
                  title: Text('${e['name']}'),
                  subtitle: Text('${e['employeeCode'] ?? ''} · ${(e['designation'] as Map?)?['name'] ?? '—'}'),
                  onChanged: (v) => setS(() => v == true ? selected.add(id) : selected.remove(id)),
                );
              }).toList(),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Assign')),
          ],
        ),
      ),
    );
    if (ok == true && selected.isNotEmpty) {
      try {
        await repo.bulkAssignEmployees(widget.projectId, employeeIds: selected.toList());
        _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final projectTeams = (_project?['projectTeams'] as List? ?? []);
    final assignments = (_project?['assignments'] as List? ?? []);
    final tasks = (_project?['tasks'] as List? ?? []);
    final logs = (_project?['auditLogs'] as List? ?? []);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppAppBar(
        title: _project?['name']?.toString() ?? 'Project Details',
        onBack: () => Navigator.pop(context),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _project == null
              ? const AppEmptyState(title: 'Project not found')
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
                          Text('${_project!['name']} (${_project!['code']})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 6),
                          Text('Status: ${_project!['status']} · Progress: ${_project!['progressPercent'] ?? 0}%'),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _assignTeams,
                                  icon: const Icon(RemixIcons.team_line, size: 16),
                                  label: const Text('Assign Teams'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _assignEmployees,
                                  icon: const Icon(RemixIcons.user_add_line, size: 16),
                                  label: const Text('Assign Employees'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text('Assigned Teams (${projectTeams.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    if (projectTeams.isEmpty)
                      const Text('No teams assigned.')
                    else
                      ...projectTeams.map((pt) {
                        final team = (pt as Map)['team'] as Map?;
                        return Card(
                          child: ListTile(
                            title: Text('${team?['name'] ?? ''}'),
                            subtitle: Text('${(team?['members'] as List? ?? []).length} members'),
                            trailing: IconButton(
                              icon: const Icon(RemixIcons.delete_bin_line, color: Colors.red, size: 18),
                              onPressed: () async {
                                await ref.read(companyAdminRepositoryProvider).removeTeamFromProject(widget.projectId, pt['teamId'] as int);
                                _load();
                              },
                            ),
                          ),
                        );
                      }),
                    const SizedBox(height: 14),
                    Text('Assigned Resources (${assignments.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    ...assignments.map((a) {
                      final emp = (a as Map)['employee'] as Map?;
                      final teamName = (a['sourceTeam'] as Map?)?['name'];
                      return Card(
                        child: ListTile(
                          title: Text('${emp?['firstName'] ?? ''} ${emp?['lastName'] ?? ''}'.trim()),
                          subtitle: Text('${a['roleName']} (${a['allocationPercent']}%) ${teamName != null ? '· Team: $teamName' : ''}'),
                          trailing: IconButton(
                            icon: const Icon(RemixIcons.delete_bin_line, color: Colors.red, size: 18),
                            onPressed: () async {
                              await ref.read(companyAdminRepositoryProvider).removeAssignment(a['id'] as int);
                              _load();
                            },
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 14),
                    Text('Project Tasks (${tasks.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    ...tasks.take(10).map((t) => Card(
                          child: ListTile(
                            title: Text('${(t as Map)['title']}'),
                            subtitle: Text('${t['status']} · ${t['priority']}'),
                          ),
                        )),
                    const SizedBox(height: 14),
                    Text('Activity History (${logs.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    ...logs.take(8).map((l) => ListTile(
                          dense: true,
                          title: Text('${(l as Map)['action']}'.replaceAll('_', ' ')),
                          subtitle: Text('${l['actorLabel']}'),
                        )),
                  ],
                ),
    );
  }
}
