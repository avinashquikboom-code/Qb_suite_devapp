import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/dev_chat_repository.dart';

class DevProjectGroupInfoView extends ConsumerStatefulWidget {
  const DevProjectGroupInfoView({super.key, required this.groupId});

  final int groupId;

  @override
  ConsumerState<DevProjectGroupInfoView> createState() =>
      _DevProjectGroupInfoViewState();
}

class _DevProjectGroupInfoViewState
    extends ConsumerState<DevProjectGroupInfoView> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _group;
  List<Map<String, dynamic>> _history = [];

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
    final repo = ref.read(devChatRepositoryProvider);
    try {
      final groupFuture = repo.getProjectGroupDetails(widget.groupId);
      final historyFuture = repo.getProjectGroupMembershipHistory(widget.groupId);
      final group = await groupFuture;
      final history = await historyFuture;
      if (!mounted) return;
      setState(() {
        _group = group;
        _history = history;
        _loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err.toString();
        _loading = false;
      });
    }
  }

  Future<void> _editGroup() async {
    final g = _group;
    if (g == null) return;
    final titleCtrl = TextEditingController(text: (g['title'] ?? '').toString());
    final descCtrl = TextEditingController(text: (g['description'] ?? '').toString());

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Project Group'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Group Name')),
            const SizedBox(height: 10),
            TextField(controller: descCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    try {
      await ref.read(devChatRepositoryProvider).updateProjectGroup(
            widget.groupId,
            title: titleCtrl.text.trim(),
            description: descCtrl.text.trim(),
          );
      _load();
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update failed: $err')));
    }
  }

  Future<void> _removeMember(int empId, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Member'),
        content: Text('Remove $name from this project group? Historical messages will remain preserved.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(devChatRepositoryProvider).removeProjectGroupMember(widget.groupId, empId);
      _load();
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $err')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = _group;
    final members = (g?['members'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final sharedMedia = (g?['sharedMedia'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final creator = g?['createdBy'] is Map
        ? '${g!['createdBy']['firstName']} ${g['createdBy']['lastName']}'.trim()
        : '—';
    final createdAt = DateTime.tryParse('${g?['createdAt'] ?? ''}');
    final createdStr = createdAt != null ? DateFormat('d MMM yyyy').format(createdAt.toLocal()) : '—';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0.5,
        title: Text(
          'Group Information',
          style: AppTypography.inter(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
        ),
        actions: [
          if (g != null)
            IconButton(
              onPressed: _editGroup,
              icon: const Icon(Remix.edit_line, color: AppColors.primary),
              tooltip: 'Edit Group',
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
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
                          Text(
                            (g?['title'] ?? 'Project Group').toString(),
                            style: AppTypography.inter(fontSize: 18, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Project: ${g?['project']?['name'] ?? '—'} (${g?['project']?['code'] ?? ''})',
                            style: AppTypography.inter(fontSize: 12.5, color: AppColors.primary, fontWeight: FontWeight.w700),
                          ),
                          if ((g?['description'] ?? '').toString().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              g!['description'].toString(),
                              style: AppTypography.inter(fontSize: 13, color: AppColors.textSecondary),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Text(
                            'Created by $creator · $createdStr',
                            style: AppTypography.inter(fontSize: 11.5, color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${g?['onlineCount'] ?? 0} online · ${g?['totalCount'] ?? members.length} members',
                            style: AppTypography.inter(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text('Members (${members.length})', style: AppTypography.inter(fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    ...members.map((m) {
                      final emp = m['employee'] as Map? ?? {};
                      final empId = int.tryParse('${emp['id']}') ?? 0;
                      final name = (emp['fullName'] ?? '${emp['firstName']} ${emp['lastName']}').toString();
                      final desig = (emp['designation'] is Map ? emp['designation']['name'] : 'Developer').toString();
                      final role = (m['role'] ?? 'MEMBER').toString();
                      final online = emp['isOnline'] == true;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                              child: Text(name.isNotEmpty ? name[0] : 'D', style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(name, style: AppTypography.inter(fontSize: 13.5, fontWeight: FontWeight.w700)),
                                      if (role == 'ADMIN') ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                          decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(6)),
                                          child: Text('Admin', style: AppTypography.inter(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.primary)),
                                        ),
                                      ],
                                    ],
                                  ),
                                  Text(
                                    '$desig · ${online ? 'Online' : 'Offline'}',
                                    style: AppTypography.inter(fontSize: 11.5, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => _removeMember(empId, name),
                              icon: const Icon(Remix.user_unfollow_line, size: 18, color: Colors.redAccent),
                              tooltip: 'Remove member',
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 16),
                    Text('Shared Media & Documents (${sharedMedia.length})', style: AppTypography.inter(fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    if (sharedMedia.isEmpty)
                      Text('No files shared in this group yet.', style: AppTypography.inter(fontSize: 12.5, color: AppColors.textSecondary))
                    else
                      ...sharedMedia.take(10).map((att) => Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                const Icon(Remix.file_line, size: 18, color: AppColors.primary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    (att['originalFileName'] ?? att['fileName'] ?? 'File').toString(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.inter(fontSize: 12.5, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          )),
                    const SizedBox(height: 16),
                    Text('Membership History (${_history.length})', style: AppTypography.inter(fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    ..._history.take(15).map((h) {
                      final dt = DateTime.tryParse('${h['createdAt'] ?? ''}');
                      final dateStr = dt != null ? DateFormat('d MMM, hh:mm a').format(dt.toLocal()) : '';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${h['action']}', style: AppTypography.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                                  if ((h['note'] ?? '').toString().isNotEmpty)
                                    Text('${h['note']}', style: AppTypography.inter(fontSize: 11.5, color: AppColors.textSecondary)),
                                ],
                              ),
                            ),
                            Text(dateStr, style: AppTypography.inter(fontSize: 10.5, color: AppColors.textSecondary)),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
    );
  }
}
