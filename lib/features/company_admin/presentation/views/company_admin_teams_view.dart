import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/company_admin_providers.dart';

class CompanyAdminTeamsView extends ConsumerStatefulWidget {
  const CompanyAdminTeamsView({super.key});

  @override
  ConsumerState<CompanyAdminTeamsView> createState() =>
      _CompanyAdminTeamsViewState();
}

class _CompanyAdminTeamsViewState extends ConsumerState<CompanyAdminTeamsView> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _teams = [];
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
      final res = await ref.read(companyAdminRepositoryProvider).listTeams(
            search: _searchCtrl.text,
            status: _status,
            limit: 100,
          );
      final items = (res['items'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (mounted) {
        setState(() {
          _teams = items;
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

  Future<void> _openCreateOrEdit({Map<String, dynamic>? team}) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => _TeamFormPage(team: team),
      ),
    );
    if (saved == true) _load();
  }

  void _openDetails(int teamId) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => _TeamDetailPage(teamId: teamId),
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
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onSubmitted: (_) => _load(),
                      decoration: InputDecoration(
                        hintText: 'Search teams...',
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
                    onPressed: () => _openCreateOrEdit(),
                    icon: const Icon(RemixIcons.add_line, size: 18),
                    label: const Text('New Team'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final st in ['ALL', 'ACTIVE', 'INACTIVE'])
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
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? AppErrorWidget(
                        message: _error!,
                        onRetry: _load,
                      )
                    : _teams.isEmpty
                        ? const AppEmptyState(title: 'No teams found')
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: _teams.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final t = _teams[i];
                              final leader = (t['leader'] as Map?)?['name'] ?? 'Unassigned';
                              final members = t['memberCount'] ?? (t['members'] as List? ?? []).length;
                              final projects = (t['assignedProjects'] as List? ?? []).length;
                              final active = t['isActive'] != false;
                              return InkWell(
                                onTap: () => _openDetails(t['id'] as int),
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
                                        backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                                        child: Icon(RemixIcons.team_line, color: AppColors.primary, size: 20),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${t['name'] ?? ''}',
                                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                            ),
                                            Text(
                                              'Lead: $leader · $members members · $projects projects',
                                              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: active
                                              ? AppColors.primary.withValues(alpha: 0.12)
                                              : Colors.grey.shade200,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          active ? 'ACTIVE' : 'INACTIVE',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: active ? AppColors.primary : Colors.grey.shade700,
                                          ),
                                        ),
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

class _TeamFormPage extends ConsumerStatefulWidget {
  const _TeamFormPage({this.team});
  final Map<String, dynamic>? team;

  @override
  ConsumerState<_TeamFormPage> createState() => _TeamFormPageState();
}

class _TeamFormPageState extends ConsumerState<_TeamFormPage> {
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _isActive = true;
  int? _leaderId;
  final Set<int> _memberIds = {};
  List<Map<String, dynamic>> _employees = [];

  @override
  void initState() {
    super.initState();
    final t = widget.team;
    if (t != null) {
      _nameCtrl.text = t['name']?.toString() ?? '';
      _descCtrl.text = (t['cleanDescription'] ?? t['description'] ?? '').toString();
      _isActive = t['isActive'] != false;
      _leaderId = t['leaderId'] as int?;
      for (final m in (t['members'] as List? ?? [])) {
        final id = (m as Map)['employeeId'] as int?;
        if (id != null) _memberIds.add(id);
      }
      if (_leaderId != null) _memberIds.add(_leaderId!);
    }
    _loadEmployees();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadEmployees() async {
    try {
      final res = await ref
          .read(companyAdminRepositoryProvider)
          .listEmployees(status: 'ACTIVE', limit: 100);
      final items = (res['items'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (mounted) {
        setState(() {
          _employees = items;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Team name is required')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final repo = ref.read(companyAdminRepositoryProvider);
      final members = Set<int>.from(_memberIds);
      if (_leaderId != null) members.add(_leaderId!);
      final payload = {
        'name': _nameCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'leaderId': _leaderId,
        'memberIds': members.toList(),
        'isActive': _isActive,
      };
      if (widget.team != null) {
        await repo.updateTeam(widget.team!['id'] as int, payload);
      } else {
        await repo.createTeam(payload);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppAppBar(
        title: widget.team != null ? 'Edit Team' : 'Create Team',
        onBack: () => Navigator.pop(context),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Team Name *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  title: const Text('Active Team'),
                  value: _isActive,
                  onChanged: (v) => setState(() => _isActive = v),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int?>(
                  initialValue: _leaderId,
                  decoration: const InputDecoration(labelText: 'Team Lead', border: OutlineInputBorder()),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('Unassigned')),
                    ..._employees.map((e) => DropdownMenuItem<int?>(
                          value: e['id'] as int,
                          child: Text('${e['name']} (${e['employeeCode'] ?? ''})'),
                        )),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _leaderId = v;
                      if (v != null) _memberIds.add(v);
                    });
                  },
                ),
                const SizedBox(height: 16),
                Text('Select Team Members (${_memberIds.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                ..._employees.map((e) {
                  final id = e['id'] as int;
                  final isLead = _leaderId == id;
                  return CheckboxListTile(
                    dense: true,
                    value: _memberIds.contains(id),
                    title: Text('${e['name']}'),
                    subtitle: Text('${e['employeeCode'] ?? ''} · ${(e['designation'] as Map?)?['name'] ?? '—'}'),
                    onChanged: isLead
                        ? null
                        : (checked) {
                            setState(() {
                              if (checked == true) {
                                _memberIds.add(id);
                              } else {
                                _memberIds.remove(id);
                              }
                            });
                          },
                  );
                }),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Saving...' : 'Save Team'),
                ),
              ],
            ),
    );
  }
}

class _TeamDetailPage extends ConsumerStatefulWidget {
  const _TeamDetailPage({required this.teamId});
  final int teamId;

  @override
  ConsumerState<_TeamDetailPage> createState() => _TeamDetailPageState();
}

class _TeamDetailPageState extends ConsumerState<_TeamDetailPage> {
  bool _loading = true;
  Map<String, dynamic>? _team;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await ref.read(companyAdminRepositoryProvider).getTeam(widget.teamId);
      if (mounted) setState(() => _team = data);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = (_team?['members'] as List? ?? []);
    final projects = (_team?['assignedProjects'] as List? ?? []);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppAppBar(
        title: _team?['name']?.toString() ?? 'Team Details',
        onBack: () => Navigator.pop(context),
        actions: [
          if (_team != null)
            IconButton(
              icon: const Icon(RemixIcons.edit_line),
              onPressed: () async {
                final updated = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute<bool>(builder: (_) => _TeamFormPage(team: _team)),
                );
                if (updated == true) _load();
              },
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _team == null
              ? const AppEmptyState(title: 'Team not found')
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
                          Text('${_team!['name']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text('Lead: ${(_team!['leader'] as Map?)?['name'] ?? 'Unassigned'}'),
                          if ((_team!['cleanDescription'] ?? '').toString().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text('${_team!['cleanDescription']}', style: TextStyle(color: AppColors.textSecondary)),
                          ],
                          const SizedBox(height: 12),
                          if (_team!['isActive'] != false)
                            OutlinedButton.icon(
                              onPressed: () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('Deactivate Team?'),
                                    content: const Text('Existing project task history will be preserved.'),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                                      ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Deactivate')),
                                    ],
                                  ),
                                );
                                if (ok == true) {
                                  await ref.read(companyAdminRepositoryProvider).deactivateTeam(widget.teamId);
                                  if (context.mounted) Navigator.pop(context);
                                }
                              },
                              icon: const Icon(RemixIcons.forbid_line, size: 16, color: Colors.red),
                              label: const Text('Deactivate Team', style: TextStyle(color: Colors.red)),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text('Assigned Projects (${projects.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    if (projects.isEmpty)
                      const Text('No projects assigned.')
                    else
                      ...projects.map((p) => Card(
                            child: ListTile(
                              title: Text('${(p as Map)['name']} (${p['code']})'),
                              subtitle: Text('${p['status']}'),
                            ),
                          )),
                    const SizedBox(height: 14),
                    Text('Members (${members.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    ...members.map((m) {
                      final emp = (m as Map)['employee'] as Map?;
                      final empId = m['employeeId'] as int;
                      final isLead = _team!['leaderId'] == empId;
                      return Card(
                        child: ListTile(
                          title: Text('${emp?['name'] ?? 'Employee #$empId'}'),
                          subtitle: Text('${emp?['employeeCode'] ?? ''} · ${(emp?['designation'] as Map?)?['name'] ?? '—'}'),
                          trailing: isLead
                              ? Chip(label: const Text('LEAD', style: TextStyle(fontSize: 10)))
                              : IconButton(
                                  icon: const Icon(RemixIcons.delete_bin_line, color: Colors.red, size: 18),
                                  onPressed: () async {
                                    await ref
                                        .read(companyAdminRepositoryProvider)
                                        .removeTeamMember(widget.teamId, empId);
                                    _load();
                                  },
                                ),
                        ),
                      );
                    }),
                  ],
                ),
    );
  }
}
