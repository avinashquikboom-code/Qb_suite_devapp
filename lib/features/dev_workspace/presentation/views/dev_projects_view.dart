import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../data/repositories/dev_repository.dart';
import '../../../dev_chat/data/dev_chat_repository.dart';
import '../../../dev_chat/presentation/views/dev_chat_room_view.dart';
import '../../../dev_chat/presentation/views/dev_create_project_group_view.dart';
import '../../../workspace/presentation/providers/production_providers.dart';
import 'dev_create_project_view.dart';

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

  Future<void> _openCreateProject() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(builder: (_) => const DevCreateProjectView()),
    );
    if (created == true) _load();
  }

  Future<void> _openAddMemberModal(
    int projectId,
    List<dynamic> existingAssignments,
    VoidCallback onUpdated,
  ) async {
    final repo = ref.read(devRepositoryProvider);
    final members = await repo.fetchTeamMembers();
    if (!mounted) return;

    final existingIds = existingAssignments
        .map((a) => int.tryParse('${a['employeeId'] ?? a['employee']?['id']}'))
        .whereType<int>()
        .toSet();

    int? selectedEmpId;
    String roleName = 'Developer';
    final allocCtrl = TextEditingController(text: '50');
    final notesCtrl = TextEditingController();
    String search = '';

    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final filtered = members.where((m) {
            final q = search.trim().toLowerCase();
            if (q.isEmpty) return true;
            final name = ('${m['firstName'] ?? ''} ${m['lastName'] ?? ''} ${m['fullName'] ?? ''}').toLowerCase();
            final code = ('${m['employeeCode'] ?? ''}').toLowerCase();
            return name.contains(q) || code.contains(q);
          }).toList();

          return SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.78,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                16 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Add Team Member', style: AppTypography.bold.copyWith(fontSize: 16)),
                  const SizedBox(height: 8),
                  TextField(
                    onChanged: (v) => setModalState(() => search = v),
                    decoration: const InputDecoration(
                      hintText: 'Search Development employees...',
                      prefixIcon: Icon(Remix.search_line, size: 18),
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final m = filtered[i];
                        final id = int.tryParse('${m['id']}') ?? 0;
                        final already = existingIds.contains(id);
                        final selected = selectedEmpId == id;
                        final name = ('${m['fullName'] ?? '${m['firstName'] ?? ''} ${m['lastName'] ?? ''}'}').trim();
                        return Material(
                          type: MaterialType.transparency,
                          child: ListTile(
                            dense: true,
                            enabled: !already,
                            selected: selected,
                            selectedTileColor: AppColors.lightPrimary,
                          title: Text('$name (${m['employeeCode'] ?? ''})'),
                          subtitle: Text(
                            already
                                ? 'Already assigned'
                                : (m['designation']?['name'] ?? 'Developer').toString(),
                          ),
                          trailing: already
                              ? const Icon(Remix.check_line, color: AppColors.primary)
                              : (selected
                                  ? const Icon(Remix.checkbox_circle_fill, color: AppColors.primary)
                                  : null),
                          onTap: already
                              ? null
                              : () => setModalState(() => selectedEmpId = id),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          initialValue: roleName,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Project Role', isDense: true),
                          items: const [
                            DropdownMenuItem(value: 'Developer', child: Text('Developer')),
                            DropdownMenuItem(value: 'Senior Developer', child: Text('Senior Developer')),
                            DropdownMenuItem(value: 'Technical Lead', child: Text('Technical Lead')),
                            DropdownMenuItem(value: 'Flutter Developer', child: Text('Flutter Developer')),
                            DropdownMenuItem(value: 'Backend Developer', child: Text('Backend Developer')),
                            DropdownMenuItem(value: 'Frontend Developer', child: Text('Frontend Developer')),
                            DropdownMenuItem(value: 'QA Engineer', child: Text('QA Engineer')),
                            DropdownMenuItem(value: 'DevOps Engineer', child: Text('DevOps Engineer')),
                          ],
                          onChanged: (v) {
                            if (v != null) setModalState(() => roleName = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: allocCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Alloc %', isDense: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(labelText: 'Responsibilities (optional)', isDense: true),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                      onPressed: selectedEmpId == null
                          ? null
                          : () async {
                              try {
                                await repo.addProjectTeamMember(projectId, {
                                  'employeeId': selectedEmpId,
                                  'roleName': roleName,
                                  'allocationPercent': int.tryParse(allocCtrl.text) ?? 50,
                                  if (notesCtrl.text.trim().isNotEmpty) 'notes': notesCtrl.text.trim(),
                                });
                                if (ctx.mounted) Navigator.pop(ctx, true);
                              } catch (err) {
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('$err')));
                                }
                              }
                            },
                      child: const Text('Add to Project'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      allocCtrl.dispose();
      notesCtrl.dispose();
    });
    if (added == true) onUpdated();
  }

  Future<void> _openProjectDetail(int projectId) async {
    final profile = ref.read(employeeProfileProvider).asData?.value ?? {};
    final myEmpId = int.tryParse('${profile['id'] ?? profile['employeeId'] ?? 0}') ?? 0;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => FutureBuilder<List<dynamic>>(
        future: Future.wait([
          ref.read(devRepositoryProvider).fetchProjectDetail(projectId),
          ref.read(devRepositoryProvider).fetchProjectTasks(projectId).catchError((_) => <Map<String, dynamic>>[]),
          ref.read(devRepositoryProvider).fetchProjectIssues(projectId).catchError((_) => <Map<String, dynamic>>[]),
        ]),
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const SizedBox(height: 280, child: AppLoader());
          }
          if (snap.hasError || !snap.hasData) {
            return SizedBox(height: 240, child: Center(child: Text('${snap.error ?? 'Failed to load'}')));
          }
          final p = snap.data![0] as Map<String, dynamic>;
          final projectTasks = snap.data![1] as List<Map<String, dynamic>>;
          final projectIssues = snap.data![2] as List<Map<String, dynamic>>;
          final techs = (p['technologies'] as List?) ?? [];
          final milestones = (p['milestones'] as List?) ?? [];
          final assignments = (p['assignments'] as List?) ?? [];
          final docs = (p['documents'] as List?) ?? [];
          final creator = p['createdByEmployee'] as Map?;
          final approvalStatus = (p['approvalStatus'] ?? 'APPROVED').toString();
          final canManageTeam = approvalStatus == 'APPROVED' &&
              (p['createdByEmployeeId'] == myEmpId ||
                  p['projectManagerId'] == myEmpId ||
                  assignments.any((a) =>
                      a['employeeId'] == myEmpId &&
                      '${a['roleName']}'.toLowerCase().contains('lead')));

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
                Text('Status: ${p['status']} · Approval: ${approvalStatus.replaceAll('_', ' ')} · Progress: ${p['progressPercent'] ?? 0}%', style: AppTypography.medium.copyWith(color: AppColors.primary)),
                if (creator != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Created By: ${creator['firstName']} ${creator['lastName']} (${creator['employeeCode'] ?? ''})',
                    style: AppTypography.regular.copyWith(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
                if (p['rejectionReason'] != null && '${p['rejectionReason']}'.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Admin Note: ${p['rejectionReason']}',
                    style: AppTypography.regular.copyWith(fontSize: 12, color: Colors.red),
                  ),
                ],
                if (p['description'] != null) ...[
                  const SizedBox(height: 10),
                  Text(p['description'].toString(), style: AppTypography.regular.copyWith(color: AppColors.textSecondary)),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      try {
                        final conv = await ref.read(devChatRepositoryProvider).createOrGetProjectGroup(projectId);
                        if (!mounted) return;
                        final convId = int.tryParse('${conv['id']}') ?? 0;
                        await Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => DevChatRoomView(
                              conversationId: convId,
                              initialTitle: (conv['title'] ?? p['name'] ?? 'Project Group').toString(),
                              initialType: 'PROJECT_GROUP',
                            ),
                          ),
                        );
                      } catch (_) {
                        if (!mounted) return;
                        await Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => DevCreateProjectGroupView(initialProjectId: projectId),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Remix.chat_3_line, size: 18, color: Colors.white),
                    label: const Text('Team Chat'),
                  ),
                ),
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
                Row(
                  children: [
                    Text('Team Members (${assignments.length})', style: AppTypography.semiBold),
                    const Spacer(),
                    if (canManageTeam)
                      TextButton.icon(
                        onPressed: () => _openAddMemberModal(projectId, assignments, () {
                          Navigator.pop(ctx);
                          _openProjectDetail(projectId);
                        }),
                        icon: const Icon(Remix.user_add_line, size: 16, color: AppColors.primary),
                        label: const Text('Add Member'),
                      ),
                  ],
                ),
                for (final a in assignments)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${a['employee']?['firstName'] ?? ''} ${a['employee']?['lastName'] ?? ''}'),
                    subtitle: Text('${a['roleName'] ?? a['roleTitle'] ?? 'Developer'} · ${a['allocationPercent'] ?? 100}%'),
                    trailing: canManageTeam
                        ? IconButton(
                            icon: const Icon(Remix.user_unfollow_line, size: 16, color: Colors.redAccent),
                            onPressed: () async {
                              await ref.read(devRepositoryProvider).removeProjectTeamMember(
                                    projectId,
                                    int.parse('${a['id']}'),
                                  );
                              if (ctx.mounted) {
                                Navigator.pop(ctx);
                                _openProjectDetail(projectId);
                              }
                            },
                          )
                        : null,
                  ),
                const SizedBox(height: 10),
                Text('Tasks (${projectTasks.length})', style: AppTypography.semiBold),
                for (final t in projectTasks.take(10))
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${t['title'] ?? 'Task'}'),
                    subtitle: Text('${t['status'] ?? ''} · ${t['priority'] ?? ''}'),
                  ),
                const SizedBox(height: 10),
                Text('Issues & Bugs (${projectIssues.length})', style: AppTypography.semiBold),
                for (final iss in projectIssues.take(10))
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${iss['title'] ?? 'Issue'}'),
                    subtitle: Text('${iss['status'] ?? ''} · ${iss['severity'] ?? ''}'),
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
          child: Row(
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
              FilledButton.icon(
                onPressed: _openCreateProject,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Remix.add_line, size: 18, color: Colors.white),
                label: const Text('New'),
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
