import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../data/repositories/dev_repository.dart';

const _issueSeverities = ['CRITICAL', 'HIGH', 'MEDIUM', 'LOW'];
const _issueStatuses = [
  'OPEN',
  'ASSIGNED',
  'IN_PROGRESS',
  'FIXED',
  'READY_FOR_TESTING',
  'REOPENED',
  'CLOSED',
];

class DevIssuesView extends ConsumerStatefulWidget {
  const DevIssuesView({super.key});

  @override
  ConsumerState<DevIssuesView> createState() => _DevIssuesViewState();
}

class _DevIssuesViewState extends ConsumerState<DevIssuesView> {
  bool _loading = true;
  String? _error;
  String _status = '';
  String _severity = '';
  List<Map<String, dynamic>> _issues = [];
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
      final results = await Future.wait([
        ref.read(devRepositoryProvider).fetchIssues(status: _status, severity: _severity),
        ref.read(devRepositoryProvider).fetchProjects(),
      ]);
      if (mounted) {
        setState(() {
          _issues = results[0];
          _projects = results[1];
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openReportBugModal() async {
    if (_projects.isEmpty) return;
    int selectedProjectId = _projects.first['id'] as int;
    String severity = 'MEDIUM';
    String priority = 'MEDIUM';
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final stepsCtrl = TextEditingController();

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
              Text('Report New Bug / Issue', style: AppTypography.bold.copyWith(fontSize: 17)),
              const SizedBox(height: 12),
              AppDropdown<int>(
                label: 'Project',
                value: selectedProjectId,
                items: _projects.map((p) => DropdownMenuItem(value: p['id'] as int, child: Text(p['name'].toString()))).toList(),
                onChanged: (v) {
                  if (v != null) selectedProjectId = v;
                },
              ),
              const SizedBox(height: 10),
              AppTextField(label: 'Bug Title *', controller: titleCtrl),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: AppDropdown<String>(
                      label: 'Severity',
                      value: severity,
                      items: _issueSeverities.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                      onChanged: (v) {
                        if (v != null) severity = v;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppDropdown<String>(
                      label: 'Priority',
                      value: priority,
                      items: _issueSeverities.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                      onChanged: (v) {
                        if (v != null) priority = v;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              AppTextField(label: 'Description', controller: descCtrl),
              const SizedBox(height: 10),
              AppTextField(label: 'Reproduction Steps', controller: stepsCtrl),
              const SizedBox(height: 14),
              AppButton(
                label: 'Submit Bug Report',
                onPressed: () async {
                  if (titleCtrl.text.trim().isEmpty) return;
                  await ref.read(devRepositoryProvider).createIssue(
                    projectId: selectedProjectId,
                    title: titleCtrl.text.trim(),
                    description: descCtrl.text.trim(),
                    reproductionSteps: stepsCtrl.text.trim(),
                    severity: severity,
                    priority: priority,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  _load();
                },
              ),
            ],
          ),
        ),
      ),
    );
    titleCtrl.dispose();
    descCtrl.dispose();
    stepsCtrl.dispose();
  }

  Future<void> _openIssueDetail(Map<String, dynamic> issue) async {
    String curStatus = issue['status']?.toString() ?? 'OPEN';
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
              Text(issue['title']?.toString() ?? 'Issue', style: AppTypography.bold.copyWith(fontSize: 17)),
              const SizedBox(height: 4),
              Text('${issue['project']?['name'] ?? ''} · Severity: ${issue['severity']}', style: AppTypography.medium.copyWith(color: AppColors.danger, fontSize: 12)),
              if (issue['description'] != null) ...[
                const SizedBox(height: 8),
                Text(issue['description'].toString(), style: AppTypography.regular),
              ],
              const SizedBox(height: 12),
              AppDropdown<String>(
                label: 'Issue Status',
                value: _issueStatuses.contains(curStatus) ? curStatus : 'OPEN',
                items: _issueStatuses.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                onChanged: (v) async {
                  if (v == null) return;
                  await ref.read(devRepositoryProvider).updateIssueStatus(issue['id'] as int, v);
                  if (ctx.mounted) Navigator.pop(ctx);
                  _load();
                },
              ),
              const SizedBox(height: 12),
              AppTextField(label: 'Add Comment', controller: commentCtrl),
              const SizedBox(height: 10),
              AppButton(
                label: 'Post Comment',
                onPressed: () async {
                  if (commentCtrl.text.trim().isEmpty) return;
                  await ref.read(devRepositoryProvider).addIssueComment(issue['id'] as int, commentCtrl.text.trim());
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
              Row(
                children: [
                  Expanded(
                    child: AppDropdown<String>(
                      label: 'Status',
                      value: _status,
                      items: [
                        const DropdownMenuItem(value: '', child: Text('All Statuses')),
                        ..._issueStatuses.map((s) => DropdownMenuItem(value: s, child: Text(s))),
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
                      label: 'Severity',
                      value: _severity,
                      items: [
                        const DropdownMenuItem(value: '', child: Text('All Severities')),
                        ..._issueSeverities.map((s) => DropdownMenuItem(value: s, child: Text(s))),
                      ],
                      onChanged: (v) {
                        _severity = v ?? '';
                        _load();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: AppButton(label: 'Report New Bug', onPressed: _openReportBugModal),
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
                    : _issues.isEmpty
                        ? const AppEmptyState(title: 'No issues reported')
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: _issues.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final item = _issues[i];
                              return InkWell(
                                onTap: () => _openIssueDetail(item),
                                child: AppCard(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(item['title']?.toString() ?? 'Issue', style: AppTypography.semiBold.copyWith(fontSize: 15)),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${item['project']?['name'] ?? 'Project'} · ${item['severity']} · ${item['status']}',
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
