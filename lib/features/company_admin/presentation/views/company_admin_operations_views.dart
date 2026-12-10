import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/company_admin_providers.dart';

class CompanyAdminTasksView extends ConsumerStatefulWidget {
  const CompanyAdminTasksView({super.key});

  @override
  ConsumerState<CompanyAdminTasksView> createState() =>
      _CompanyAdminTasksViewState();
}

class _CompanyAdminTasksViewState extends ConsumerState<CompanyAdminTasksView> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _tasks = [];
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
      final res = await ref.read(companyAdminRepositoryProvider).listTasks(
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
          _tasks = items;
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

  Future<void> _createTask() async {
    final repo = ref.read(companyAdminRepositoryProvider);
    final projRes = await repo.listProjects(limit: 50);
    final projects = (projRes['items'] as List? ?? []).whereType<Map>().toList();
    if (!mounted || projects.isEmpty) return;

    int projectId = projects.first['id'] as int;
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String priority = 'MEDIUM';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Create Task'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: projectId,
                  decoration: const InputDecoration(labelText: 'Project'),
                  items: projects
                      .map((p) => DropdownMenuItem<int>(
                            value: p['id'] as int,
                            child: Text('${p['name']}'),
                          ))
                      .toList(),
                  onChanged: (v) => setS(() => projectId = v ?? projectId),
                ),
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Task Title *')),
                TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
                DropdownButtonFormField<String>(
                  initialValue: priority,
                  decoration: const InputDecoration(labelText: 'Priority'),
                  items: ['LOW', 'MEDIUM', 'HIGH', 'CRITICAL']
                      .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                      .toList(),
                  onChanged: (v) => setS(() => priority = v ?? 'MEDIUM'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty) return;
                await repo.createTask({
                  'projectId': projectId,
                  'title': titleCtrl.text.trim(),
                  'description': descCtrl.text.trim(),
                  'priority': priority,
                });
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    descCtrl.dispose();
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppAppBar(
        title: 'Company Tasks',
        onBack: () => Navigator.pop(context),
        actions: [
          IconButton(icon: const Icon(RemixIcons.add_line), onPressed: _createTask),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onSubmitted: (_) => _load(),
                  decoration: InputDecoration(
                    hintText: 'Search tasks...',
                    prefixIcon: const Icon(RemixIcons.search_line, size: 18),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final st in ['ALL', 'TODO', 'ASSIGNED', 'IN_PROGRESS', 'IN_REVIEW', 'COMPLETED', 'BLOCKED'])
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
              onRefresh: _load,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? AppErrorWidget(message: _error!, onRetry: _load)
                      : _tasks.isEmpty
                          ? const AppEmptyState(title: 'No tasks found')
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: _tasks.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 8),
                              itemBuilder: (_, i) {
                                final t = _tasks[i];
                                final proj = (t['project'] as Map?)?['name'] ?? '—';
                                final emp = t['assignedEmployee'] as Map?;
                                final empName = emp != null
                                    ? '${emp['firstName'] ?? ''} ${emp['lastName'] ?? ''}'.trim()
                                    : 'Unassigned';
                                return Card(
                                  child: ListTile(
                                    title: Text('${t['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                    subtitle: Text('$proj · $empName · ${t['priority']}'),
                                    trailing: DropdownButton<String>(
                                      value: ['TODO', 'ASSIGNED', 'IN_PROGRESS', 'IN_REVIEW', 'TESTING', 'COMPLETED', 'BLOCKED'].contains(t['status'])
                                          ? t['status'].toString()
                                          : 'TODO',
                                      underline: const SizedBox.shrink(),
                                      items: ['TODO', 'ASSIGNED', 'IN_PROGRESS', 'IN_REVIEW', 'TESTING', 'COMPLETED', 'BLOCKED']
                                          .map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 11))))
                                          .toList(),
                                      onChanged: (next) async {
                                        if (next == null) return;
                                        await ref.read(companyAdminRepositoryProvider).updateTask(t['id'] as int, {'status': next});
                                        _load();
                                      },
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

class CompanyAdminIssuesView extends ConsumerStatefulWidget {
  const CompanyAdminIssuesView({super.key});

  @override
  ConsumerState<CompanyAdminIssuesView> createState() =>
      _CompanyAdminIssuesViewState();
}

class _CompanyAdminIssuesViewState
    extends ConsumerState<CompanyAdminIssuesView> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _issues = [];
  String _status = 'ALL';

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
      final res = await ref
          .read(companyAdminRepositoryProvider)
          .listIssues(status: _status, limit: 50);
      final items = (res['items'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (mounted) {
        setState(() {
          _issues = items;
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

  Future<void> _convertToTask(Map<String, dynamic> issue) async {
    try {
      await ref
          .read(companyAdminRepositoryProvider)
          .convertIssueToTask(issue['id'] as int);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Feature request converted to linked task')),
        );
      }
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppAppBar(
        title: 'Issues & Bugs',
        onBack: () => Navigator.pop(context),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(
              children: [
                for (final st in ['ALL', 'OPEN', 'IN_PROGRESS', 'FIXED', 'REOPENED', 'CLOSED'])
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
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? AppErrorWidget(message: _error!, onRetry: _load)
                      : _issues.isEmpty
                          ? const AppEmptyState(title: 'No issues found')
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: _issues.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 8),
                              itemBuilder: (_, i) {
                                final iss = _issues[i];
                                final proj = (iss['project'] as Map?)?['name'] ?? '—';
                                final isFeature =
                                    iss['issueType'] == 'NEW_FEATURE_REQUEST' ||
                                    iss['issueType'] == 'ENHANCEMENT_REQUEST';
                                final alreadyConverted = iss['relatedTaskId'] != null;
                                return Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${iss['title'] ?? ''}',
                                                style: const TextStyle(fontWeight: FontWeight.w700),
                                              ),
                                            ),
                                            Chip(label: Text('${iss['status']}', style: const TextStyle(fontSize: 10))),
                                          ],
                                        ),
                                        Text('$proj · ${iss['severity']} · ${iss['issueType']}', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                        if (isFeature && !alreadyConverted) ...[
                                          const SizedBox(height: 8),
                                          OutlinedButton.icon(
                                            onPressed: () => _convertToTask(iss),
                                            icon: const Icon(RemixIcons.task_line, size: 16),
                                            label: const Text('Convert to Linked Task'),
                                          ),
                                        ],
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

class CompanyAdminAttendanceView extends ConsumerStatefulWidget {
  const CompanyAdminAttendanceView({super.key});

  @override
  ConsumerState<CompanyAdminAttendanceView> createState() =>
      _CompanyAdminAttendanceViewState();
}

class _CompanyAdminAttendanceViewState
    extends ConsumerState<CompanyAdminAttendanceView> {
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];
  Map<String, dynamic> _summary = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(companyAdminRepositoryProvider).listAttendance(limit: 40);
      if (mounted) {
        setState(() {
          _items = (res['items'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
          _summary = (res['summary'] as Map?)?.cast<String, dynamic>() ?? {};
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppAppBar(title: 'Company Attendance', onBack: () => Navigator.pop(context)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _summary.entries
                        .map((e) => Chip(label: Text('${e.key}: ${e.value}')))
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  if (_items.isEmpty)
                    const AppEmptyState(title: 'No attendance records')
                  else
                    ..._items.map((a) {
                      final emp = a['employee'] as Map?;
                      final name = emp != null ? '${emp['firstName'] ?? ''} ${emp['lastName'] ?? ''}'.trim() : 'Employee';
                      return Card(
                        child: ListTile(
                          title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('${'${a['date'] ?? ''}'.split('T').first} · ${a['status']}'),
                          trailing: Text(a['isLate'] == true ? 'LATE' : 'ON TIME', style: TextStyle(fontSize: 11, color: a['isLate'] == true ? Colors.orange : AppColors.primary, fontWeight: FontWeight.w700)),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}

class CompanyAdminWorkSessionsView extends ConsumerStatefulWidget {
  const CompanyAdminWorkSessionsView({super.key});

  @override
  ConsumerState<CompanyAdminWorkSessionsView> createState() =>
      _CompanyAdminWorkSessionsViewState();
}

class _CompanyAdminWorkSessionsViewState
    extends ConsumerState<CompanyAdminWorkSessionsView> {
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(companyAdminRepositoryProvider).listWorkSessions(limit: 40);
      if (mounted) {
        setState(() {
          _items = (res['items'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmtDuration(dynamic seconds) {
    final s = (seconds is num ? seconds.toInt() : 0);
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    return '${h}h ${m}m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppAppBar(title: 'Work Sessions', onBack: () => Navigator.pop(context)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _items.isEmpty
                  ? const AppEmptyState(title: 'No work sessions found')
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final w = _items[i];
                        final emp = w['employee'] as Map?;
                        final proj = (w['project'] as Map?)?['name'] ?? 'General';
                        return Card(
                          child: ListTile(
                            title: Text('${emp?['firstName'] ?? ''} ${emp?['lastName'] ?? ''}'.trim()),
                            subtitle: Text('$proj · Work: ${_fmtDuration(w['totalWorkSeconds'])} · Paused: ${_fmtDuration(w['totalPausedSeconds'])}'),
                            trailing: Chip(label: Text('${w['status']}', style: const TextStyle(fontSize: 10))),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}

class CompanyAdminOvertimeView extends ConsumerStatefulWidget {
  const CompanyAdminOvertimeView({super.key});

  @override
  ConsumerState<CompanyAdminOvertimeView> createState() =>
      _CompanyAdminOvertimeViewState();
}

class _CompanyAdminOvertimeViewState
    extends ConsumerState<CompanyAdminOvertimeView> {
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(companyAdminRepositoryProvider).listOvertime(limit: 40);
      if (mounted) {
        setState(() {
          _items = (res['items'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppAppBar(title: 'Overtime Requests', onBack: () => Navigator.pop(context)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _items.isEmpty
                  ? const AppEmptyState(title: 'No overtime requests')
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final ot = _items[i];
                        final emp = ot['employee'] as Map?;
                        final pending = ot['status'] == 'PENDING';
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('${emp?['firstName'] ?? ''} ${emp?['lastName'] ?? ''}'.trim(), style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Chip(label: Text('${ot['status']}', style: const TextStyle(fontSize: 10))),
                                  ],
                                ),
                                Text('${ot['reason'] ?? ''} · ${'${ot['date'] ?? ''}'.split('T').first}', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                if (pending) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      OutlinedButton(
                                        onPressed: () async {
                                          await ref.read(companyAdminRepositoryProvider).rejectOvertime(ot['id'] as int);
                                          _load();
                                        },
                                        child: const Text('Reject'),
                                      ),
                                      const SizedBox(width: 8),
                                      ElevatedButton(
                                        onPressed: () async {
                                          await ref.read(companyAdminRepositoryProvider).approveOvertime(ot['id'] as int);
                                          _load();
                                        },
                                        child: const Text('Approve'),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}

class CompanyAdminSharedFilesView extends ConsumerStatefulWidget {
  const CompanyAdminSharedFilesView({super.key});

  @override
  ConsumerState<CompanyAdminSharedFilesView> createState() =>
      _CompanyAdminSharedFilesViewState();
}

class _CompanyAdminSharedFilesViewState
    extends ConsumerState<CompanyAdminSharedFilesView> {
  bool _loading = true;
  List<Map<String, dynamic>> _files = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ref.read(companyAdminRepositoryProvider).listStorageItems();
      if (mounted) {
        setState(() {
          _files = (res['files'] as List? ?? res['items'] as List? ?? [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openFile(Map<String, dynamic> file) async {
    final fileId = file['id'] as int;
    final name = (file['name'] ?? file['originalName'] ?? 'File').toString();
    final mime = (file['mimeType'] ?? '').toString().toLowerCase();
    try {
      final url = await ref.read(companyAdminRepositoryProvider).getFilePresignedUrl(fileId);
      if (!mounted || url == null || url.isEmpty) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
          content: mime.startsWith('image/')
              ? Image.network(url, fit: BoxFit.contain)
              : SelectableText('Secure download URL (expires soon):\n\n$url'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppAppBar(title: 'Shared Files', onBack: () => Navigator.pop(context)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _files.isEmpty
                  ? const AppEmptyState(title: 'No shared files found')
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _files.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final f = _files[i];
                        return Card(
                          child: ListTile(
                            leading: Icon(RemixIcons.file_text_line, color: AppColors.primary),
                            title: Text('${f['name'] ?? f['originalName'] ?? 'File'}'),
                            subtitle: Text('${f['mimeType'] ?? ''} · ${f['sizeBytes'] ?? 0} bytes'),
                            trailing: IconButton(
                              icon: const Icon(RemixIcons.download_line),
                              onPressed: () => _openFile(f),
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}

class CompanyAdminReportsView extends ConsumerStatefulWidget {
  const CompanyAdminReportsView({super.key});

  @override
  ConsumerState<CompanyAdminReportsView> createState() =>
      _CompanyAdminReportsViewState();
}

class _CompanyAdminReportsViewState
    extends ConsumerState<CompanyAdminReportsView> {
  bool _loading = true;
  Map<String, dynamic> _report = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await ref.read(companyAdminRepositoryProvider).getReports();
      if (mounted) {
        setState(() {
          _report = data;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasks = (_report['taskCompletion'] as List? ?? []);
    final projects = (_report['projectProgress'] as List? ?? []);
    final teams = (_report['teamPerformance'] as List? ?? []);
    final workload = (_report['employeeWorkload'] as List? ?? []);
    final issues = (_report['issuesSummary'] as List? ?? []);
    final attendance = (_report['attendanceSummary'] as List? ?? []);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppAppBar(title: 'Company Reports', onBack: () => Navigator.pop(context)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _ReportCard(
                    title: 'Task Completion',
                    lines: tasks.map((t) => '${(t as Map)['status']}: ${t['count']}').toList(),
                  ),
                  _ReportCard(
                    title: 'Project Progress',
                    lines: projects.map((p) => '${(p as Map)['name']}: ${p['progressPercent']}% (${p['status']})').toList(),
                  ),
                  _ReportCard(
                    title: 'Team Performance',
                    lines: teams.map((t) => '${(t as Map)['name']} · ${t['memberCount']} members · ${t['projectCount']} projects').toList(),
                  ),
                  _ReportCard(
                    title: 'Employee Workload',
                    lines: workload.map((e) => '${(e as Map)['name']}: ${e['allocationPercent']}% (${e['taskCount']} tasks)').toList(),
                  ),
                  _ReportCard(
                    title: 'Issues & Bugs Summary',
                    lines: issues.map((i) => '${(i as Map)['status']}: ${i['count']}').toList(),
                  ),
                  _ReportCard(
                    title: 'Attendance Summary',
                    lines: attendance.map((a) => '${(a as Map)['status']}: ${a['count']}').toList(),
                  ),
                ],
              ),
            ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.title, required this.lines});
  final String title;
  final List<String> lines;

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
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 8),
          if (lines.isEmpty)
            Text('No data', style: TextStyle(fontSize: 12, color: AppColors.textSecondary))
          else
            ...lines.map((l) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• $l', style: const TextStyle(fontSize: 12.5)),
                )),
        ],
      ),
    );
  }
}
