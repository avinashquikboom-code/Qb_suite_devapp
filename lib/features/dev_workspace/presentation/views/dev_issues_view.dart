import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../data/repositories/dev_repository.dart';
import '../widgets/dev_attachments_section.dart';

const _issueSeverities = ['CRITICAL', 'HIGH', 'MEDIUM', 'LOW'];
const _issuePriorities = ['URGENT', 'HIGH', 'MEDIUM', 'LOW'];
const _issueTypes = [
  ('BUG', 'Bug'),
  ('TECHNICAL_ISSUE', 'Technical Issue'),
  ('NEW_FEATURE_REQUEST', 'New Feature Request'),
  ('ENHANCEMENT_REQUEST', 'Enhancement Request'),
  ('UI_UX_ISSUE', 'UI/UX Issue'),
  ('API_ISSUE', 'API Issue'),
  ('PERFORMANCE_ISSUE', 'Performance Issue'),
];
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
  bool _loadingMore = false;
  bool _hasMore = true;
  int _requestSeq = 0;
  String? _error;
  int _sectionTab = 0; // 0: All Issues, 1: My Reported Issues
  String _selectedChip = 'ALL';
  final String _severity = '';
  String _search = '';
  int _page = 1;
  static const _pageSize = 20;

  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _issues = [];
  List<Map<String, dynamic>> _projects = [];

  static const _filterChips = <(String, String)>[
    ('ALL', 'All'),
    ('ASSIGNED_TO_ME', 'Assigned to Me'),
    ('REPORTED_BY_ME', 'Reported by Me'),
    ('OPEN', 'Open'),
    ('IN_PROGRESS', 'In Progress'),
    ('FIXED', 'Fixed'),
    ('READY_FOR_TESTING', 'Ready for Testing'),
    ('REOPENED', 'Reopened'),
    ('CLOSED', 'Closed'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool loadMore = false}) async {
    if (loadMore) {
      if (_loadingMore || !_hasMore) return;
      setState(() => _loadingMore = true);
    } else {
      setState(() {
        _loading = true;
        _error = null;
        _page = 1;
        _hasMore = true;
      });
    }

    final seq = ++_requestSeq;
    try {
      String? scope;
      String? status;
      if (_sectionTab == 1) {
        scope = 'MY_REPORTED';
      }
      if (_selectedChip == 'ASSIGNED_TO_ME' ||
          _selectedChip == 'REPORTED_BY_ME') {
        scope = _selectedChip;
      } else if (_selectedChip != 'ALL') {
        status = _selectedChip;
      }

      final targetPage = loadMore ? _page + 1 : 1;
      final repo = ref.read(devRepositoryProvider);

      if (loadMore) {
        final more = await repo.fetchIssues(
          scope: scope,
          status: status,
          severity: _severity,
          search: _search,
          page: targetPage,
          limit: _pageSize,
        );
        if (mounted && seq == _requestSeq) {
          setState(() {
            _page = targetPage;
            _issues.addAll(more);
            _hasMore = more.length >= _pageSize;
          });
        }
      } else {
        final results = await Future.wait([
          repo.fetchIssueStats(),
          repo.fetchIssues(
            scope: scope,
            status: status,
            severity: _severity,
            search: _search,
            page: 1,
            limit: _pageSize,
          ),
          repo.fetchProjects(),
        ]);
        if (mounted && seq == _requestSeq) {
          final rows = results[1] as List<Map<String, dynamic>>;
          setState(() {
            _stats = results[0] as Map<String, dynamic>;
            _issues = rows;
            _projects = results[2] as List<Map<String, dynamic>>;
            _hasMore = rows.length >= _pageSize;
          });
        }
      }
    } catch (e) {
      if (mounted && seq == _requestSeq) {
        setState(() => _error = e is AppFailure ? e.message : e.toString());
      }
    } finally {
      if (mounted && seq == _requestSeq) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _openReportBugModal() async {
    if (_projects.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No authorized projects available.')),
      );
      return;
    }

    List<Map<String, dynamic>> tasks = [];
    try {
      tasks = await ref.read(devRepositoryProvider).fetchTasks();
    } catch (_) {}

    if (!mounted) return;
    int selectedProjectId = _projects.first['id'] as int;
    int? relatedTaskId;
    String issueType = 'BUG';
    String severity = 'MEDIUM';
    String priority = 'MEDIUM';
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final stepsCtrl = TextEditingController();
    final expectedCtrl = TextEditingController();
    final actualCtrl = TextEditingController();
    final attachmentUrlCtrl = TextEditingController();
    List<Map<String, dynamic>> uploadedAttachments = [];
    final notesCtrl = TextEditingController();

    var saving = false;
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
                16, 16, 16, MediaQuery.viewInsetsOf(ctx).bottom + 16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Report Issue / Feature Request',
                      style: AppTypography.bold.copyWith(fontSize: 17)),
                  const SizedBox(height: 12),
                  AppDropdown<int>(
                    label: 'Project *',
                    value: selectedProjectId,
                    items: _projects
                        .map((p) => DropdownMenuItem(
                            value: p['id'] as int,
                            child: Text(p['name'].toString())))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setSheetState(() {
                          selectedProjectId = v;
                          relatedTaskId = null;
                        });
                      }
                    },
                  ),
                  if (tasks.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int?>(
                      initialValue: relatedTaskId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Related Task (Optional)',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                            value: null, child: Text('None')),
                        ...tasks
                            .where((t) =>
                                int.tryParse('${t['projectId']}') ==
                                selectedProjectId)
                            .map((t) => DropdownMenuItem<int?>(
                                  value: int.tryParse('${t['id']}'),
                                  child: Text(
                                    t['title']?.toString() ?? 'Task',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                )),
                      ],
                      onChanged: (v) =>
                          setSheetState(() => relatedTaskId = v),
                    ),
                  ],
                  const SizedBox(height: 10),
                  AppDropdown<String>(
                    label: 'Issue Type *',
                    value: issueType,
                    items: _issueTypes
                        .map((t) =>
                            DropdownMenuItem(value: t.$1, child: Text(t.$2)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setSheetState(() => issueType = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  AppTextField(label: 'Issue Title *', controller: titleCtrl),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: AppDropdown<String>(
                          label: 'Severity',
                          value: severity,
                          items: _issueSeverities
                              .map((s) =>
                                  DropdownMenuItem(value: s, child: Text(s)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setSheetState(() => severity = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AppDropdown<String>(
                          label: 'Priority',
                          value: priority,
                          items: _issuePriorities
                              .map((s) =>
                                  DropdownMenuItem(value: s, child: Text(s)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setSheetState(() => priority = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AppTextField(label: 'Description', controller: descCtrl),
                  const SizedBox(height: 10),
                  AppTextField(
                      label: 'Steps to Reproduce', controller: stepsCtrl),
                  const SizedBox(height: 10),
                  AppTextField(
                      label: 'Expected Result', controller: expectedCtrl),
                  const SizedBox(height: 10),
                  AppTextField(label: 'Actual Result', controller: actualCtrl),
                  const SizedBox(height: 10),
                  AppTextField(
                      label: 'Screenshot / Video Link (optional)',
                      controller: attachmentUrlCtrl),
                  const SizedBox(height: 10),
                  AppTextField(
                      label: 'Additional Notes', controller: notesCtrl),
                  const SizedBox(height: 10),
                  DevAttachmentsSection(
                    repository: ref.read(devRepositoryProvider),
                    attachments: uploadedAttachments,
                    onChanged: (next) => setSheetState(() {
                      uploadedAttachments = next;
                    }),
                  ),
                  const SizedBox(height: 12),
                  AppButton(
                    label: saving ? 'Submitting...' : 'Submit Issue',
                    onPressed: saving
                        ? null
                        : () async {
                            if (titleCtrl.text.trim().isEmpty) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                    content: Text('Issue title is required.')),
                              );
                              return;
                            }
                            setSheetState(() => saving = true);
    try {
                              final url = attachmentUrlCtrl.text.trim();
                              await ref.read(devRepositoryProvider).createIssue(
                                    projectId: selectedProjectId,
                                    relatedTaskId: relatedTaskId,
                                    issueType: issueType,
                                    title: titleCtrl.text.trim(),
                                    description: descCtrl.text.trim(),
                                    reproductionSteps: stepsCtrl.text.trim(),
                                    expectedResult: expectedCtrl.text.trim(),
                                    actualResult: actualCtrl.text.trim(),
                                    notes: notesCtrl.text.trim(),
                                    severity: severity,
                                    priority: priority,
                                    attachmentsJson: [
                                      ...uploadedAttachments,
                                      if (url.isNotEmpty)
                                        {
                                          'name': 'Attachment',
                                          'url': url,
                                        },
                                    ].isNotEmpty
                                        ? [
                                            ...uploadedAttachments,
                                            if (url.isNotEmpty)
                                              {
                                                'name': 'Attachment',
                                                'url': url,
                                              },
                                          ]
                                        : null,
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
      titleCtrl.dispose();
      descCtrl.dispose();
      stepsCtrl.dispose();
      expectedCtrl.dispose();
      actualCtrl.dispose();
      attachmentUrlCtrl.dispose();
      notesCtrl.dispose();
    });

    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Issue submitted successfully.')),
      );
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'dev_issues_fab',
        onPressed: _openReportBugModal,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Remix.bug_line),
        label: const Text('Report Issue'),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _SectionToggleButton(
                        label: 'All Issues',
                        selected: _sectionTab == 0,
                        onTap: () {
                          if (_sectionTab == 0) return;
                          setState(() => _sectionTab = 0);
                          _load();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SectionToggleButton(
                        label: 'My Reported Issues',
                        selected: _sectionTab == 1,
                        onTap: () {
                          if (_sectionTab == 1) return;
                          setState(() => _sectionTab = 1);
                          _load();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                AppSearchBar(
                  onChanged: (v) {
                    _search = v;
                    _load();
                  },
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _filterChips.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (_, i) {
                      final chip = _filterChips[i];
                      return ChoiceChip(
                        label: Text(chip.$2),
                        selected: _selectedChip == chip.$1,
                        selectedColor: AppColors.lightPrimary,
                        onSelected: (_) {
                          setState(() => _selectedChip = chip.$1);
                          _load();
                        },
                      );
                    },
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
                    : RefreshIndicator(
                        color: AppColors.primary,
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                          children: [
                            GridView.count(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisCount: 3,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                              childAspectRatio: 1.45,
                              children: [
                                _IssueStatTile(
                                  label: 'Total',
                                  value: '${_stats['totalIssues'] ?? _issues.length}',
                                  color: AppColors.textPrimary,
                                ),
                                _IssueStatTile(
                                  label: 'Open',
                                  value: '${_stats['openIssues'] ?? 0}',
                                  color: const Color(0xFF2563EB),
                                ),
                                _IssueStatTile(
                                  label: 'In Progress',
                                  value: '${_stats['inProgressIssues'] ?? 0}',
                                  color: const Color(0xFFD97706),
                                ),
                                _IssueStatTile(
                                  label: 'Critical',
                                  value: '${_stats['criticalIssues'] ?? 0}',
                                  color: AppColors.danger,
                                ),
                                _IssueStatTile(
                                  label: 'Fixed',
                                  value: '${_stats['fixedIssues'] ?? 0}',
                                  color: AppColors.darkPrimary,
                                ),
                                _IssueStatTile(
                                  label: 'Reopened',
                                  value: '${_stats['reopenedIssues'] ?? 0}',
                                  color: const Color(0xFF7C3AED),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (_issues.isEmpty)
                              const AppEmptyState(title: 'No issues found')
                            else ...[
                              for (final item in _issues)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _IssueListCard(
                                    item: item,
                                    onTap: () async {
                                      await Navigator.push<void>(
                                        context,
                                        MaterialPageRoute<void>(
                                          builder: (_) => DevIssueDetailView(
                                            issueId: int.parse('${item['id']}'),
                                          ),
                                        ),
                                      );
                                      _load();
                                    },
                                  ),
                                ),
                              if (_hasMore)
                                Center(
                                  child: TextButton(
                                    onPressed: _loadingMore
                                        ? null
                                        : () => _load(loadMore: true),
                                    child: Text(_loadingMore
                                        ? 'Loading...'
                                        : 'Load More'),
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _SectionToggleButton extends StatelessWidget {
  const _SectionToggleButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.lightPrimary : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary : const Color(0xFFE2E8F0),
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: AppTypography.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selected ? AppColors.darkPrimary : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _IssueStatTile extends StatelessWidget {
  const _IssueStatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: AppTypography.inter(
                fontSize: 18, fontWeight: FontWeight.w800, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _IssueListCard extends StatelessWidget {
  const _IssueListCard({required this.item, required this.onTap});
  final Map<String, dynamic> item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sev = (item['severity'] ?? 'MEDIUM').toString();
    final st = (item['status'] ?? 'OPEN').toString();
    final type = (item['issueType'] ?? 'BUG').toString();
    final isFeature =
        type == 'NEW_FEATURE_REQUEST' || type == 'ENHANCEMENT_REQUEST';
    final assignee = item['assignedTo'] is Map
        ? '${item['assignedTo']['firstName'] ?? ''} ${item['assignedTo']['lastName'] ?? ''}'
            .trim()
        : 'Unassigned';
    final reporter = item['reportedByName']?.toString() ?? 'Developer';
    final created = (item['createdAt']?.toString() ?? '').split('T').first;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '#${item['id']}',
                  style: AppTypography.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkPrimary,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item['title']?.toString() ?? 'Issue',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.inter(
                        fontSize: 14.5, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: sev == 'CRITICAL' || sev == 'HIGH'
                        ? AppColors.danger.withValues(alpha: 0.12)
                        : AppColors.lightPrimary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    sev,
                    style: AppTypography.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: sev == 'CRITICAL' || sev == 'HIGH'
                          ? AppColors.danger
                          : AppColors.darkPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                _MiniTag(
                    label: item['project']?['name']?.toString() ?? 'Project'),
                _MiniTag(
                  label: isFeature
                      ? 'Feature Request'
                      : type.replaceAll('_', ' '),
                  highlight: isFeature,
                ),
                _MiniTag(label: st.replaceAll('_', ' ')),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'By $reporter · Assigned: ${assignee.isEmpty ? 'Unassigned' : assignee} · $created',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.regular
                  .copyWith(fontSize: 11.5, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.label, this.highlight = false});
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: highlight ? const Color(0xFFEDE9FE) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTypography.inter(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: highlight ? const Color(0xFF6D28D9) : AppColors.textPrimary,
        ),
      ),
    );
  }
}

class DevIssueDetailView extends ConsumerStatefulWidget {
  const DevIssueDetailView({super.key, required this.issueId});
  final int issueId;

  @override
  ConsumerState<DevIssueDetailView> createState() => _DevIssueDetailViewState();
}

class _DevIssueDetailViewState extends ConsumerState<DevIssueDetailView> {
  final _commentCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _issue = {};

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
      final data =
          await ref.read(devRepositoryProvider).fetchIssueDetail(widget.issueId);
      if (mounted) setState(() => _issue = data);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is AppFailure ? e.message : e.toString());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openAssignSheet() async {
    List<Map<String, dynamic>> team = [];
    try {
      team = await ref.read(devRepositoryProvider).fetchTeamMembers();
    } catch (_) {}
    if (!mounted || team.isEmpty) return;

    int selectedId = int.parse('${team.first['id']}');
    final notesCtrl = TextEditingController();
    final assigned = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            18, 16, 18, MediaQuery.viewInsetsOf(ctx).bottom + 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Assign Issue',
                style: AppTypography.inter(
                    fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: selectedId,
              decoration: InputDecoration(
                labelText: 'Select Developer *',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: team
                  .map((m) => DropdownMenuItem<int>(
                        value: int.parse('${m['id']}'),
                        child: Text(m['name']?.toString() ?? 'Developer'),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v != null) selectedId = v;
              },
            ),
            const SizedBox(height: 10),
            AppTextField(label: 'Assignment Notes', controller: notesCtrl),
            const SizedBox(height: 12),
            AppButton(
              label: 'Assign Developer',
              onPressed: () async {
    try {
                  await ref.read(devRepositoryProvider).assignIssue(
                        widget.issueId,
                        assignedToId: selectedId,
                        notes: notesCtrl.text.trim(),
                      );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                        content:
                            Text(e is AppFailure ? e.message : e.toString()),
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
    Future<void>.delayed(const Duration(milliseconds: 400), notesCtrl.dispose);
    if (assigned == true) _load();
  }

  Future<void> _convertToTask() async {
    try {
      await ref.read(devRepositoryProvider).convertIssueToTask(widget.issueId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Issue converted into a development task.')),
        );
        _load();
      }
    } catch (e) {
      if (mounted) {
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
    final comments = (_issue['comments'] as List?) ?? const [];
    final convertedTasks = (_issue['convertedTasks'] as List?) ?? const [];
    final statusHistory = (_issue['statusHistory'] as List?) ?? const [];
    final assignmentHistory = (_issue['assignmentHistory'] as List?) ?? const [];
    final status = _issue['status']?.toString() ?? 'OPEN';
    final isFeature = _issue['issueType'] == 'NEW_FEATURE_REQUEST' ||
        _issue['issueType'] == 'ENHANCEMENT_REQUEST';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text('Issue #${widget.issueId}',
            style: AppTypography.inter(fontSize: 17, fontWeight: FontWeight.w800)),
        actions: [
          if (!_loading && _error == null) ...[
            TextButton(
              onPressed: _openAssignSheet,
              child: const Text('Assign'),
            ),
            TextButton(
              onPressed: _convertToTask,
              child: const Text('To Task'),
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
                          Text(_issue['title']?.toString() ?? 'Issue',
                              style: AppTypography.inter(
                                  fontSize: 17, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 6),
                          Text(
                            '${_issue['project']?['name'] ?? ''} · ${(_issue['issueType'] ?? 'BUG').toString().replaceAll('_', ' ')} · ${_issue['severity'] ?? ''}',
                            style: AppTypography.regular.copyWith(
                                fontSize: 12.5, color: AppColors.textSecondary),
                          ),
                          if (_issue['relatedTask'] is Map) ...[
                            const SizedBox(height: 6),
                            _MiniTag(
                              label:
                                  'Linked Task #${_issue['relatedTask']['id']} · ${_issue['relatedTask']['title'] ?? ''}',
                              highlight: true,
                            ),
                          ],
                          if (_issue['reportedByName'] != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Reported by ${_issue['reportedByName']}',
                              style: AppTypography.regular.copyWith(
                                  fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                          if (isFeature &&
                              _issue['featureApprovalStatus'] != null) ...[
                            const SizedBox(height: 6),
                            _MiniTag(
                              label:
                                  'Feature Review: ${_issue['featureApprovalStatus']}',
                              highlight: true,
                            ),
                          ],
                          if (_issue['description'] != null) ...[
                            const SizedBox(height: 10),
                            Text(_issue['description'].toString(),
                                style: AppTypography.regular),
                          ],
                          if (_issue['reproductionSteps'] != null) ...[
                            const SizedBox(height: 8),
                            Text('Steps: ${_issue['reproductionSteps']}',
                                style: AppTypography.regular.copyWith(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary)),
                          ],
                          if (_issue['expectedResult'] != null) ...[
                            const SizedBox(height: 6),
                            Text('Expected: ${_issue['expectedResult']}',
                                style: AppTypography.regular.copyWith(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary)),
                          ],
                          if (_issue['actualResult'] != null) ...[
                            const SizedBox(height: 6),
                            Text('Actual: ${_issue['actualResult']}',
                                style: AppTypography.regular.copyWith(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary)),
                          ],
                          const SizedBox(height: 12),
                          AppDropdown<String>(
                            label: 'Issue Status',
                            value:
                                _issueStatuses.contains(status) ? status : 'OPEN',
                            items: _issueStatuses
                                .map((s) => DropdownMenuItem(
                                    value: s,
                                    child: Text(s.replaceAll('_', ' '))))
                                .toList(),
                            onChanged: (v) async {
                              if (v == null) return;
    try {
                                await ref
                                    .read(devRepositoryProvider)
                                    .updateIssueStatus(widget.issueId, v);
                                _load();
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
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
                    if (convertedTasks.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text('Converted Tasks (${convertedTasks.length})',
                          style: AppTypography.inter(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      for (final t in convertedTasks)
                        if (t is Map)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: AppCard(
                              child: Text('${t['title']} · ${t['status']}',
                                  style: AppTypography.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ),
                    ],
                    if (assignmentHistory.isNotEmpty || statusHistory.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text('Issue Timeline',
                          style: AppTypography.inter(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      for (final s in statusHistory)
                        if (s is Map)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: AppCard(
                              child: Text(
                                '${s['fromStatus'] ?? 'NEW'} → ${s['toStatus']} by ${s['changedByName'] ?? 'Team'}',
                                style: AppTypography.regular.copyWith(fontSize: 12.5),
                              ),
                            ),
                          ),
                      for (final a in assignmentHistory)
                        if (a is Map)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: AppCard(
                              child: Text(
                                'Assigned to ${a['newAssignee']?['firstName'] ?? ''} ${a['newAssignee']?['lastName'] ?? ''} by ${a['assignedBy']?['firstName'] ?? ''}',
                                style: AppTypography.regular.copyWith(fontSize: 12.5),
                              ),
                            ),
                          ),
                    ],
                    const SizedBox(height: 12),
                    DevAttachmentsSection(
                      repository: ref.read(devRepositoryProvider),
                      attachments: _issue['attachmentsJson'] is List
                          ? (_issue['attachmentsJson'] as List)
                              .whereType<Map>()
                              .map((e) => Map<String, dynamic>.from(e))
                              .toList()
                          : const [],
                      onAttachImmediate: (added) async {
                        await ref
                            .read(devRepositoryProvider)
                            .addIssueAttachments(widget.issueId, added);
                        final fresh = await ref
                            .read(devRepositoryProvider)
                            .fetchIssueDetail(widget.issueId);
                        if (mounted) {
                          setState(() {
                            _issue = fresh;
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
                        label: 'Add Comment', controller: _commentCtrl),
                    const SizedBox(height: 8),
                    AppButton(
                      label: 'Post Comment',
                      onPressed: () async {
                        if (_commentCtrl.text.trim().isEmpty) return;
                        await ref
                            .read(devRepositoryProvider)
                            .addIssueComment(
                                widget.issueId, _commentCtrl.text.trim());
                        _commentCtrl.clear();
                        _load();
                      },
                    ),
                  ],
                ),
    );
  }
}
