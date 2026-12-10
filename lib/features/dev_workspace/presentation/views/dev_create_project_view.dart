import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../data/repositories/dev_repository.dart';
import '../../../workspace/presentation/providers/production_providers.dart';

class DevCreateProjectView extends ConsumerStatefulWidget {
  const DevCreateProjectView({super.key});

  @override
  ConsumerState<DevCreateProjectView> createState() =>
      _DevCreateProjectViewState();
}

class _DevCreateProjectViewState extends ConsumerState<DevCreateProjectView> {
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _clientCtrl = TextEditingController();
  final _repoCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String _category = 'Software Development';
  String _priority = 'MEDIUM';
  DateTime? _startDate = DateTime.now();
  DateTime? _expectedEndDate;
  bool _submitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _clientCtrl.dispose();
    _repoCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool isStart) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (isStart ? _startDate : _expectedEndDate) ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
      } else {
        _expectedEndDate = picked;
      }
    });
  }

  Future<void> _submit() async {
    if (_nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Project Name is required.')),
      );
      return;
    }
    if (_startDate != null &&
        _expectedEndDate != null &&
        _expectedEndDate!.isBefore(_startDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Expected End Date cannot precede Start Date.')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await ref.read(devRepositoryProvider).createDevProject({
        'name': _nameCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'projectType': _category,
        if (_clientCtrl.text.trim().isNotEmpty) 'clientName': _clientCtrl.text.trim(),
        if (_repoCtrl.text.trim().isNotEmpty) 'repositoryUrl': _repoCtrl.text.trim(),
        'priority': _priority,
        if (_startDate != null) 'startDate': _startDate!.toIso8601String().slice(0, 10),
        if (_expectedEndDate != null)
          'expectedEndDate': _expectedEndDate!.toIso8601String().slice(0, 10),
        if (_notesCtrl.text.trim().isNotEmpty) 'notes': _notesCtrl.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Project submitted for Admin approval.')),
      );
      Navigator.pop(context, true);
    } catch (err) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to create project: $err')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(employeeProfileProvider).asData?.value ?? {};
    final creatorName =
        '${profile['firstName'] ?? ''} ${profile['lastName'] ?? ''}'.trim();
    final creatorCode = (profile['employeeCode'] ?? '—').toString();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0.5,
        title: Text(
          'Create Project',
          style: AppTypography.inter(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Creator Identity (Auto-Populated)',
                  style: AppTypography.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${creatorName.isNotEmpty ? creatorName : 'Authenticated Developer'} · ID: $creatorCode · Dept: Development',
                  style: AppTypography.inter(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                Text(
                  'Initial Status: Pending Admin Approval',
                  style: AppTypography.inter(fontSize: 11.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text('Project Name *', style: AppTypography.inter(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          TextField(controller: _nameCtrl, decoration: _dec('e.g. QB Customer Portal v2')),
          const SizedBox(height: 12),
          Text('Project Description', style: AppTypography.inter(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          TextField(controller: _descCtrl, maxLines: 3, decoration: _dec('Scope, goals, and deliverables...')),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Category', style: AppTypography.inter(fontSize: 13, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      isExpanded: true,
                      decoration: _dec('Category'),
                      items: const [
                        DropdownMenuItem(value: 'Software Development', child: Text('Software Dev')),
                        DropdownMenuItem(value: 'Mobile App', child: Text('Mobile App')),
                        DropdownMenuItem(value: 'Web Application', child: Text('Web App')),
                        DropdownMenuItem(value: 'API / Backend', child: Text('API / Backend')),
                        DropdownMenuItem(value: 'Internal Tool', child: Text('Internal Tool')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _category = v);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Priority', style: AppTypography.inter(fontSize: 13, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: _priority,
                      isExpanded: true,
                      decoration: _dec('Priority'),
                      items: const [
                        DropdownMenuItem(value: 'LOW', child: Text('Low')),
                        DropdownMenuItem(value: 'MEDIUM', child: Text('Medium')),
                        DropdownMenuItem(value: 'HIGH', child: Text('High')),
                        DropdownMenuItem(value: 'CRITICAL', child: Text('Critical')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _priority = v);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('Client / Customer (Optional)', style: AppTypography.inter(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          TextField(controller: _clientCtrl, decoration: _dec('e.g. Internal or Client Name')),
          const SizedBox(height: 12),
          Text('Repository URL (Optional)', style: AppTypography.inter(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          TextField(controller: _repoCtrl, decoration: _dec('https://github.com/...')),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickDate(true),
                  icon: const Icon(Remix.calendar_line, size: 16),
                  label: Text(_startDate == null
                      ? 'Start Date'
                      : 'Start: ${_startDate!.toIso8601String().substring(0, 10)}'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickDate(false),
                  icon: const Icon(Remix.calendar_check_line, size: 16),
                  label: Text(_expectedEndDate == null
                      ? 'Expected End'
                      : 'End: ${_expectedEndDate!.toIso8601String().substring(0, 10)}'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('Project Notes', style: AppTypography.inter(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          TextField(controller: _notesCtrl, maxLines: 2, decoration: _dec('Additional notes...')),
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
              icon: const Icon(Remix.folder_add_line, size: 18, color: Colors.white),
              label: Text(
                _submitting ? 'Submitting...' : 'Submit Project for Approval',
                style: AppTypography.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _dec(String hint) => InputDecoration(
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

extension on String {
  String slice(int start, int end) => substring(start, length < end ? length : end);
}
