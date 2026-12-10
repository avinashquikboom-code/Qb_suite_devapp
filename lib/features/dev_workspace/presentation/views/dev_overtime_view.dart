import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../data/repositories/dev_repository.dart';

final devOvertimeListProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String?>((ref, status) {
  return ref.watch(devRepositoryProvider).fetchDevOvertime(status: status);
});

class DevOvertimeView extends ConsumerStatefulWidget {
  const DevOvertimeView({super.key});

  @override
  ConsumerState<DevOvertimeView> createState() => _DevOvertimeViewState();
}

class _DevOvertimeViewState extends ConsumerState<DevOvertimeView> {
  String? _statusFilter;

  static const _filters = <(String?, String)>[
    (null, 'All'),
    ('PENDING', 'Pending'),
    ('APPROVED', 'Approved'),
    ('REJECTED', 'Rejected'),
    ('CANCELLED', 'Cancelled'),
  ];

  bool _canCancel(Map<String, dynamic> row) {
    final status = (row['status'] ?? '').toString().toUpperCase();
    if (status == 'PENDING') return true;
    if (status == 'APPROVED') {
      final startAt = DateTime.tryParse(row['startAt']?.toString() ?? '');
      if (row['actualStartAt'] != null || row['actualEndAt'] != null) {
        return false;
      }
      if (startAt != null && DateTime.now().isAfter(startAt)) return false;
      return true;
    }
    return false;
  }

  Future<void> _openApplyOtSheet() async {
    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const _ApplyDevOtSheet(),
    );
    if (applied == true) {
      ref.invalidate(devOvertimeListProvider(_statusFilter));
      ref.invalidate(devOvertimeListProvider(null));
    }
  }

  Future<void> _confirmCancel(Map<String, dynamic> row) async {
    final id = int.tryParse('${row['id']}') ?? 0;
    if (id <= 0) return;
    final status = (row['status'] ?? '').toString().toUpperCase();
    final reasonController = TextEditingController();
    final remarksController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          status == 'APPROVED' ? 'Request OT Cancellation?' : 'Cancel OT Request?',
          style: AppTypography.inter(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              status == 'APPROVED'
                  ? 'This approved OT request will be sent for cancellation approval. Please provide a reason.'
                  : 'Are you sure you want to cancel this pending overtime request?',
              style: AppTypography.regular
                  .copyWith(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: InputDecoration(
                labelText: status == 'APPROVED'
                    ? 'Cancellation reason *'
                    : 'Cancellation reason (optional)',
                hintText: 'e.g. Task completed within regular hours',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: remarksController,
              decoration: InputDecoration(
                labelText: 'Remarks (optional)',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Request'),
          ),
          FilledButton(
            onPressed: () {
              if (status == 'APPROVED' &&
                  reasonController.text.trim().isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                      content: Text('Please enter a cancellation reason.')),
                );
                return;
              }
              Navigator.pop(ctx, true);
            },
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Cancel OT'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await ref.read(devRepositoryProvider).cancelDevOvertime(
              id,
              reason: reasonController.text.trim().isEmpty
                  ? 'Cancelled by developer'
                  : reasonController.text.trim(),
              remarks: remarksController.text,
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Overtime request cancelled.')),
          );
          ref.invalidate(devOvertimeListProvider(_statusFilter));
          ref.invalidate(devOvertimeListProvider(null));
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
    reasonController.dispose();
    remarksController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listAsync = ref.watch(devOvertimeListProvider(_statusFilter));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'Overtime Requests',
          style: AppTypography.inter(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _openApplyOtSheet,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Remix.add_line, size: 18),
              label: const Text('Apply OT'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final item in _filters)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(item.$2),
                        selected: _statusFilter == item.$1,
                        selectedColor: AppColors.lightPrimary,
                        onSelected: (_) =>
                            setState(() => _statusFilter = item.$1),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () =>
                  ref.refresh(devOvertimeListProvider(_statusFilter).future),
              child: listAsync.when(
                loading: () => const Center(child: AppLoader()),
                error: (err, _) => AppErrorWidget(
                  message: err.toString(),
                  onRetry: () =>
                      ref.invalidate(devOvertimeListProvider(_statusFilter)),
                ),
                data: (rows) {
                  if (rows.isEmpty) {
                    return ListView(
                      children: [
                        const SizedBox(height: 80),
                        Center(
                          child: Column(
                            children: [
                              const Icon(Remix.time_line,
                                  size: 46, color: AppColors.textSecondary),
                              const SizedBox(height: 10),
                              Text(
                                'No overtime requests found',
                                style: AppTypography.inter(
                                    fontSize: 15, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Tap "Apply OT" to submit a new overtime request.',
                                style: AppTypography.regular.copyWith(
                                    fontSize: 13,
                                    color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, index) {
                      final row = rows[index];
                      final status =
                          (row['status'] ?? 'PENDING').toString().toUpperCase();
                      final mins =
                          int.tryParse('${row['approvedMinutes'] ?? row['totalMinutes']}') ??
                              0;
                      final hoursStr = '${mins ~/ 60}h ${mins % 60}m';
                      final dateStr =
                          (row['overtimeDate']?.toString() ?? '').split('T').first;
                      final canCancel = _canCancel(row);

                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: const Color(0xFFE2E8F0), width: 1.2),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  dateStr,
                                  style: AppTypography.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${row['startTime'] ?? ''} – ${row['endTime'] ?? ''}',
                                  style: AppTypography.regular.copyWith(
                                      fontSize: 12.5,
                                      color: AppColors.textSecondary),
                                ),
                                const Spacer(),
                                _OtStatusBadge(status: status),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              row['reason']?.toString() ?? 'Overtime request',
                              style: AppTypography.inter(
                                  fontSize: 13.5, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Remix.time_line,
                                    size: 14, color: AppColors.textSecondary),
                                const SizedBox(width: 4),
                                Text(
                                  'Duration: $hoursStr · ${(row['overtimeType'] ?? 'REGULAR').toString().replaceAll('_', ' ')}',
                                  style: AppTypography.regular.copyWith(
                                      fontSize: 12,
                                      color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                            if (row['cancellationReason'] != null &&
                                '${row['cancellationReason']}'.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Cancellation reason: ${row['cancellationReason']}',
                                style: AppTypography.regular.copyWith(
                                    fontSize: 12, color: AppColors.danger),
                              ),
                            ],
                            if (canCancel) ...[
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: OutlinedButton.icon(
                                  onPressed: () => _confirmCancel(row),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.danger,
                                    side: const BorderSide(
                                        color: AppColors.danger),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(10)),
                                  ),
                                  icon: const Icon(Remix.close_circle_line,
                                      size: 16),
                                  label: Text(status == 'APPROVED'
                                      ? 'Request Cancellation'
                                      : 'Cancel OT'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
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

class _OtStatusBadge extends StatelessWidget {
  const _OtStatusBadge({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    switch (status) {
      case 'APPROVED':
        bg = AppColors.lightPrimary;
        fg = AppColors.darkPrimary;
        break;
      case 'REJECTED':
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFFB91C1C);
        break;
      case 'CANCELLED':
        bg = const Color(0xFFF1F5F9);
        fg = const Color(0xFF475569);
        break;
      default:
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        status.replaceAll('_', ' '),
        style:
            AppTypography.inter(fontSize: 10.5, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }
}

class _ApplyDevOtSheet extends ConsumerStatefulWidget {
  const _ApplyDevOtSheet();

  @override
  ConsumerState<_ApplyDevOtSheet> createState() => _ApplyDevOtSheetState();
}

class _ApplyDevOtSheetState extends ConsumerState<_ApplyDevOtSheet> {
  final _reason = TextEditingController();
  final _notes = TextEditingController();
  DateTime _date = DateTime.now();
  String _type = 'AFTER_SHIFT';
  TimeOfDay _start = const TimeOfDay(hour: 19, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 21, minute: 0);
  bool _saving = false;

  @override
  void dispose() {
    _reason.dispose();
    _notes.dispose();
    super.dispose();
  }

  String _clock(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  int get _expectedMinutes {
    final s = _start.hour * 60 + _start.minute;
    var e = _end.hour * 60 + _end.minute;
    if (e <= s) e += 1440;
    return e - s;
  }

  Future<void> _submit() async {
    if (_reason.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an OT reason.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final dateStr =
          '${_date.year.toString().padLeft(4, '0')}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';
      await ref.read(devRepositoryProvider).applyDevOvertime({
        'overtimeDate': dateStr,
        'overtimeType': _type,
        'startTime': _clock(_start),
        'endTime': _clock(_end),
        'reason': _reason.text.trim(),
        if (_notes.text.trim().isNotEmpty) 'employeeNotes': _notes.text.trim(),
      });
      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Overtime request submitted.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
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
    final mins = _expectedMinutes;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 16, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Apply Overtime',
                style: AppTypography.inter(
                    fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Remix.calendar_line, color: AppColors.primary),
              title: const Text('OT Date'),
              subtitle: Text(
                  '${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}'),
              trailing: TextButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate:
                        DateTime.now().subtract(const Duration(days: 30)),
                    lastDate: DateTime.now().add(const Duration(days: 60)),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
                child: const Text('Change'),
              ),
            ),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: InputDecoration(
                labelText: 'OT Type',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: const [
                DropdownMenuItem(value: 'BEFORE_SHIFT', child: Text('Before Shift')),
                DropdownMenuItem(value: 'AFTER_SHIFT', child: Text('After Shift')),
                DropdownMenuItem(value: 'WEEKEND', child: Text('Weekend')),
                DropdownMenuItem(value: 'HOLIDAY', child: Text('Holiday')),
                DropdownMenuItem(value: 'REGULAR', child: Text('Regular')),
              ],
              onChanged: (v) => setState(() => _type = v ?? 'AFTER_SHIFT'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showTimePicker(
                          context: context, initialTime: _start);
                      if (picked != null) setState(() => _start = picked);
                    },
                    icon: const Icon(Remix.time_line, size: 16),
                    label: Text('Start: ${_clock(_start)}'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showTimePicker(
                          context: context, initialTime: _end);
                      if (picked != null) setState(() => _end = picked);
                    },
                    icon: const Icon(Remix.time_line, size: 16),
                    label: Text('End: ${_clock(_end)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Expected OT Duration: ${mins ~/ 60}h ${mins % 60}m',
              style: AppTypography.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkPrimary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reason,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'OT Reason *',
                hintText: 'e.g. Production release & hotfix deployment',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notes,
              decoration: InputDecoration(
                labelText: 'Notes (optional)',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _saving ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(_saving ? 'Submitting...' : 'Submit OT Request'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
