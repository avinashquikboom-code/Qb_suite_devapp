import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/dev_chat_repository.dart';
import 'dev_chat_room_view.dart';

class DevCreateProjectGroupView extends ConsumerStatefulWidget {
  const DevCreateProjectGroupView({super.key, this.initialProjectId});

  final int? initialProjectId;

  @override
  ConsumerState<DevCreateProjectGroupView> createState() =>
      _DevCreateProjectGroupViewState();
}

class _DevCreateProjectGroupViewState
    extends ConsumerState<DevCreateProjectGroupView> {
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _imageCtrl = TextEditingController();

  bool _loadingProjects = true;
  bool _loadingMembers = false;
  bool _submitting = false;
  String? _error;

  List<Map<String, dynamic>> _projects = [];
  Map<String, dynamic>? _selectedProject;
  List<Map<String, dynamic>> _members = [];
  final Set<int> _selectedMemberIds = {};
  int? _adminEmployeeId;
  String _visibility = 'PROJECT_MEMBERS';

  @override
  void initState() {
    super.initState();
    _loadProjects();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _imageCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProjects() async {
    setState(() {
      _loadingProjects = true;
      _error = null;
    });
    try {
      final list = await ref.read(devChatRepositoryProvider).getAuthorizedProjects();
      if (!mounted) return;
      Map<String, dynamic>? initial;
      if (widget.initialProjectId != null) {
        for (final p in list) {
          if (int.tryParse('${p['id']}') == widget.initialProjectId) {
            initial = p;
            break;
          }
        }
      }
      initial ??= list.isNotEmpty ? list.first : null;
      setState(() {
        _projects = list;
        _loadingProjects = false;
      });
      if (initial != null) {
        await _selectProject(initial);
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err.toString();
        _loadingProjects = false;
      });
    }
  }

  Future<void> _selectProject(Map<String, dynamic> proj) async {
    final pid = int.tryParse('${proj['id']}') ?? 0;
    setState(() {
      _selectedProject = proj;
      _nameCtrl.text = '${proj['name']} (${proj['code']})';
      _descCtrl.text = (proj['description'] ?? '').toString();
      _loadingMembers = true;
      _members = [];
      _selectedMemberIds.clear();
      _adminEmployeeId = null;
    });

    try {
      final mems = await ref.read(devChatRepositoryProvider).getProjectEligibleMembers(pid);
      if (!mounted) return;
      setState(() {
        _members = mems;
        for (final m in mems) {
          final id = int.tryParse('${m['id']}');
          if (id != null) _selectedMemberIds.add(id);
        }
        if (mems.isNotEmpty) {
          _adminEmployeeId = int.tryParse('${mems.first['id']}');
        }
        _loadingMembers = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMembers = false);
    }
  }

  Future<void> _submit() async {
    final proj = _selectedProject;
    if (proj == null) return;
    final pid = int.tryParse('${proj['id']}') ?? 0;
    if (pid == 0) return;

    setState(() => _submitting = true);
    try {
      final conv = await ref.read(devChatRepositoryProvider).createProjectGroup(
            projectId: pid,
            title: _nameCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            imageUrl: _imageCtrl.text.trim(),
            visibility: _visibility,
            memberIds: _selectedMemberIds.toList(),
            adminEmployeeId: _adminEmployeeId,
          );
      if (!mounted) return;
      final convId = int.tryParse('${conv['id']}') ?? 0;
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => DevChatRoomView(
            conversationId: convId,
            initialTitle: (conv['title'] ?? _nameCtrl.text).toString(),
            initialType: 'PROJECT_GROUP',
          ),
        ),
      );
    } catch (err) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not create group: $err')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final existingGroupId = _selectedProject?['existingGroupId'];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0.5,
        title: Text(
          'Create Project Group',
          style: AppTypography.inter(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: _loadingProjects
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _loadProjects,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _projects.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'You are not assigned to any active projects yet.',
                          textAlign: TextAlign.center,
                          style: AppTypography.inter(color: AppColors.textSecondary),
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Text(
                          'Select Project',
                          style: AppTypography.inter(fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<int>(
                          initialValue: int.tryParse('${_selectedProject?['id']}'),
                          decoration: _inputDec('Choose project'),
                          items: _projects.map((p) {
                            return DropdownMenuItem<int>(
                              value: int.parse('${p['id']}'),
                              child: Text('${p['name']} (${p['code']})'),
                            );
                          }).toList(),
                          onChanged: (val) {
                            final match = _projects.firstWhere(
                              (p) => int.tryParse('${p['id']}') == val,
                              orElse: () => _projects.first,
                            );
                            _selectProject(match);
                          },
                        ),
                        if (existingGroupId != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Remix.information_line, color: AppColors.primary, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'A canonical group already exists for this project. Submitting will open that group.',
                                    style: AppTypography.inter(fontSize: 12, color: AppColors.darkPrimary),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Text('Group Name', style: AppTypography.inter(fontSize: 13, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _nameCtrl,
                          decoration: _inputDec('e.g. QB Mobile App Team'),
                        ),
                        const SizedBox(height: 14),
                        Text('Group Description', style: AppTypography.inter(fontSize: 13, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _descCtrl,
                          maxLines: 3,
                          decoration: _inputDec('Purpose, deliverables, or guidelines...'),
                        ),
                        const SizedBox(height: 14),
                        Text('Group Visibility', style: AppTypography.inter(fontSize: 13, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          initialValue: _visibility,
                          decoration: _inputDec('Visibility'),
                          items: const [
                            DropdownMenuItem(value: 'PROJECT_MEMBERS', child: Text('Assigned Project Members Only')),
                            DropdownMenuItem(value: 'DEVELOPMENT_TEAM', child: Text('Development Department')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _visibility = v);
                          },
                        ),
                        const SizedBox(height: 14),
                        if (_members.isNotEmpty) ...[
                          Text('Group Admin / Moderator', style: AppTypography.inter(fontSize: 13, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<int>(
                            initialValue: _adminEmployeeId,
                            decoration: _inputDec('Select Admin'),
                            items: _members.map((m) {
                              return DropdownMenuItem<int>(
                                value: int.parse('${m['id']}'),
                                child: Text('${m['fullName']}'),
                              );
                            }).toList(),
                            onChanged: (v) => setState(() => _adminEmployeeId = v),
                          ),
                          const SizedBox(height: 14),
                        ],
                        Row(
                          children: [
                            Text(
                              'Eligible Project Team Members',
                              style: AppTypography.inter(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                            const Spacer(),
                            Text(
                              '${_selectedMemberIds.length} selected',
                              style: AppTypography.inter(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (_loadingMembers)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (_members.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Text(
                              'No Development Department members assigned to this project yet.',
                              style: AppTypography.inter(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                          )
                        else
                          ..._members.map((m) {
                            final id = int.parse('${m['id']}');
                            final checked = _selectedMemberIds.contains(id);
                            final desig = (m['designation'] is Map ? m['designation']['name'] : m['roleName']) ?? 'Developer';
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Material(
                                color: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: const BorderSide(color: AppColors.border),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: CheckboxListTile(
                                value: checked,
                                activeColor: AppColors.primary,
                                onChanged: (v) {
                                  setState(() {
                                    if (v == true) {
                                      _selectedMemberIds.add(id);
                                    } else {
                                      _selectedMemberIds.remove(id);
                                    }
                                  });
                                },
                                title: Text(
                                  '${m['fullName']}',
                                  style: AppTypography.inter(fontSize: 13.5, fontWeight: FontWeight.w700),
                                ),
                                subtitle: Text(
                                  '$desig · ${m['isOnline'] == true ? 'Online' : 'Offline'}',
                                  style: AppTypography.inter(fontSize: 11.5, color: AppColors.textSecondary),
                                ),
                              ),
                              ),
                            );
                          }),
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: _submitting ? null : _submit,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Remix.group_line, color: Colors.white, size: 18),
                            label: Text(
                              _submitting
                                  ? 'Opening...'
                                  : (existingGroupId != null ? 'Open Project Group' : 'Create Project Group'),
                              style: AppTypography.inter(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
    );
  }

  InputDecoration _inputDec(String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
    );
  }
}
