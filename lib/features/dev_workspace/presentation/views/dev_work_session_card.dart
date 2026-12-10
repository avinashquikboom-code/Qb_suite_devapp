import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../data/repositories/dev_repository.dart';

final currentWorkSessionProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(devRepositoryProvider).fetchCurrentWorkSession();
});

String formatDurationHms(int totalSeconds) {
  final safe = totalSeconds < 0 ? 0 : totalSeconds;
  final hours = safe ~/ 3600;
  final minutes = (safe % 3600) ~/ 60;
  final seconds = safe % 60;
  return '${hours.toString().padLeft(2, '0')}:'
      '${minutes.toString().padLeft(2, '0')}:'
      '${seconds.toString().padLeft(2, '0')}';
}

String formatDurationReadable(int totalSeconds) {
  final safe = totalSeconds < 0 ? 0 : totalSeconds;
  final hours = safe ~/ 3600;
  final minutes = (safe % 3600) ~/ 60;
  if (hours == 0 && minutes == 0) return '${safe}s';
  if (hours == 0) return '${minutes}m';
  return '${hours}h ${minutes}m';
}

String formatTimeLocal(dynamic iso) {
  final dt = DateTime.tryParse(iso?.toString() ?? '')?.toLocal();
  if (dt == null) return '--:--';
  final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final min = dt.minute.toString().padLeft(2, '0');
  final period = dt.hour >= 12 ? 'PM' : 'AM';
  return '$hour:$min $period';
}

class DevWorkSessionCard extends ConsumerStatefulWidget {
  const DevWorkSessionCard({super.key, this.projects = const []});

  final List<Map<String, dynamic>> projects;

  @override
  ConsumerState<DevWorkSessionCard> createState() => _DevWorkSessionCardState();
}

class _DevWorkSessionCardState extends ConsumerState<DevWorkSessionCard>
    with WidgetsBindingObserver {
  Timer? _ticker;
  int _elapsedSinceSync = 0;
  DateTime? _syncedAt;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _syncTicker(bool shouldRun) {
    if (shouldRun && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _syncedAt == null) return;
        setState(() {
          _elapsedSinceSync = DateTime.now().difference(_syncedAt!).inSeconds;
        });
      });
    } else if (!shouldRun && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(currentWorkSessionProvider);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  void _resetSyncAnchor() {
    _syncedAt = DateTime.now();
    _elapsedSinceSync = 0;
  }

  Future<void> _runAction(Future<Map<String, dynamic>> Function() action,
      {bool showSummaryOnComplete = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await action();
      _resetSyncAnchor();
      ref.invalidate(currentWorkSessionProvider);
      if (showSummaryOnComplete && mounted && result.isNotEmpty) {
        await _showSessionSummaryDialog(context, result);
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
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onStartPressed() async {
    int? selectedProjectId;
    final notesController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Start Work Session',
              style: AppTypography.inter(fontSize: 17, fontWeight: FontWeight.w800)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.projects.isNotEmpty) ...[
                Text('Project (Optional)',
                    style: AppTypography.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary)),
                const SizedBox(height: 6),
                DropdownButtonFormField<int?>(
                  initialValue: selectedProjectId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  hint: const Text('Select a project'),
                  items: [
                    const DropdownMenuItem<int?>(
                        value: null, child: Text('General Development Work')),
                    ...widget.projects.map((p) => DropdownMenuItem<int?>(
                          value: int.tryParse('${p['id']}'),
                          child: Text(
                            p['name']?.toString() ?? 'Project',
                            overflow: TextOverflow.ellipsis,
                          ),
                        )),
                  ],
                  onChanged: (v) => setDialogState(() => selectedProjectId = v),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: notesController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Work notes (optional)',
                  hintText: 'What are you working on?',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('Start Work'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      await _runAction(() => ref.read(devRepositoryProvider).startWorkSession(
            projectId: selectedProjectId,
            notes: notesController.text,
          ));
    }
    notesController.dispose();
  }

  Future<void> _onPausePressed() async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Pause Work',
            style: AppTypography.inter(fontSize: 17, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your active work timer will stop counting until you resume work.',
              style: AppTypography.regular
                  .copyWith(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: InputDecoration(
                labelText: 'Pause reason (optional)',
                hintText: 'e.g. Lunch break, Meeting',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFF59E0B)),
            child: const Text('Pause Work'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _runAction(() => ref
          .read(devRepositoryProvider)
          .pauseWorkSession(reason: reasonController.text));
    }
    reasonController.dispose();
  }

  Future<void> _onCompletePressed() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Complete Work Session?',
            style: AppTypography.inter(fontSize: 17, fontWeight: FontWeight.w800)),
        content: Text(
          'This will finalize your current work session and record total working and paused durations.',
          style: AppTypography.regular
              .copyWith(fontSize: 13, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Complete Work'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _runAction(
        () => ref.read(devRepositoryProvider).completeWorkSession(),
        showSummaryOnComplete: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(currentWorkSessionProvider);

    ref.listen(currentWorkSessionProvider, (_, next) {
      if (next.hasValue) {
        _resetSyncAnchor();
        final hasSession = next.value?['session'] is Map;
        _syncTicker(hasSession);
      } else if (next.hasError) {
        _syncTicker(false);
      }
    });

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
      ),
      child: sessionAsync.when(
        loading: () => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.lightPrimary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Remix.timer_line,
                      color: AppColors.darkPrimary, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Work Session',
                          style: AppTypography.inter(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      Text('Syncing session status...',
                          style: AppTypography.regular.copyWith(
                              fontSize: 12, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: 46,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ],
        ),
        error: (err, _) {
          final msg = err is AppFailure
              ? err.message
              : 'Could not load work session.';
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Remix.timer_line,
                        color: AppColors.danger, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Work Session',
                            style: AppTypography.inter(
                                fontSize: 15, fontWeight: FontWeight.w800)),
                        Text(
                          msg,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.regular.copyWith(
                              fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref.invalidate(currentWorkSessionProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ],
          );
        },
        data: (payload) {
          final session = payload['session'] is Map
              ? Map<String, dynamic>.from(payload['session'] as Map)
              : null;

          if (session == null) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.lightPrimary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Remix.timer_line,
                          color: AppColors.darkPrimary, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Work Session',
                              style: AppTypography.inter(
                                  fontSize: 15, fontWeight: FontWeight.w800)),
                          Text('Track active coding & pause time',
                              style: AppTypography.regular.copyWith(
                                  fontSize: 12,
                                  color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _openHistorySheet(context),
                      icon: const Icon(Remix.history_line, size: 16),
                      label: const Text('History'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _onStartPressed,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Remix.play_circle_line, size: 20),
                    label: Text(
                      _busy ? 'Starting...' : 'Start Work Session',
                      style: AppTypography.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white),
                    ),
                  ),
                ),
              ],
            );
          }

          final status = session['status']?.toString() ?? 'IN_PROGRESS';
          final isPaused = status == 'PAUSED';
          final baseWork = int.tryParse('${session['liveWorkSeconds']}') ?? 0;
          final basePause = int.tryParse('${session['livePauseSeconds']}') ?? 0;
          final baseCurrentPause =
              int.tryParse('${session['currentPauseSeconds']}') ?? 0;

          final displayWork =
              isPaused ? baseWork : baseWork + _elapsedSinceSync;
          final displayPause =
              isPaused ? basePause + _elapsedSinceSync : basePause;
          final displayCurrentPause =
              isPaused ? baseCurrentPause + _elapsedSinceSync : 0;

          final projectName =
              (session['project'] is Map ? session['project']['name'] : null)
                  ?.toString();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isPaused
                          ? const Color(0xFFFEF3C7)
                          : AppColors.lightPrimary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isPaused
                              ? Remix.pause_circle_fill
                              : Remix.record_circle_fill,
                          size: 14,
                          color: isPaused
                              ? const Color(0xFFD97706)
                              : AppColors.darkPrimary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isPaused ? 'PAUSED' : 'IN PROGRESS',
                          style: AppTypography.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: isPaused
                                ? const Color(0xFFB45309)
                                : AppColors.darkPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => _openHistorySheet(context),
                    icon: const Icon(Remix.history_line, size: 16),
                    label: const Text('History'),
                  ),
                ],
              ),
              if (projectName != null && projectName.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(projectName,
                    style: AppTypography.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary)),
              ],
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    Text(
                      isPaused ? 'WORK TIMER PAUSED' : 'ACTIVE WORK TIMER',
                      style: AppTypography.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatDurationHms(displayWork),
                      style: AppTypography.inter(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: isPaused
                            ? const Color(0xFF64748B)
                            : AppColors.darkPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _metricCell(
                            'Started At',
                            formatTimeLocal(session['startTime']),
                          ),
                        ),
                        Expanded(
                          child: _metricCell(
                            'Total Paused',
                            formatDurationHms(displayPause),
                          ),
                        ),
                        if (isPaused)
                          Expanded(
                            child: _metricCell(
                              'Paused Since ${formatTimeLocal(session['currentPauseStartedAt'])}',
                              formatDurationHms(displayCurrentPause),
                              highlight: true,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: isPaused
                        ? FilledButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _runAction(() => ref
                                    .read(devRepositoryProvider)
                                    .resumeWorkSession()),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              minimumSize: const Size.fromHeight(46),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Remix.play_circle_line, size: 18),
                            label: Text(
                              _busy ? 'Resuming...' : 'Resume Work',
                              style: AppTypography.inter(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white),
                            ),
                          )
                        : OutlinedButton.icon(
                            onPressed: _busy ? null : _onPausePressed,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFD97706),
                              side: const BorderSide(
                                  color: Color(0xFFF59E0B), width: 1.4),
                              minimumSize: const Size.fromHeight(46),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            icon:
                                const Icon(Remix.pause_circle_line, size: 18),
                            label: Text(
                              _busy ? 'Pausing...' : 'Pause Work',
                              style: AppTypography.inter(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFFB45309)),
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _onCompletePressed,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A),
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Remix.checkbox_circle_line, size: 18),
                      label: Text(
                        'Complete Work',
                        style: AppTypography.inter(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _metricCell(String label, String value, {bool highlight = false}) {
    return Column(
      children: [
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.inter(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTypography.inter(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: highlight
                ? const Color(0xFFB45309)
                : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  void _openHistorySheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const _WorkSessionHistorySheet(),
    );
  }
}

Future<void> _showSessionSummaryDialog(
    BuildContext context, Map<String, dynamic> session) {
  final workSecs = int.tryParse('${session['accumulatedWorkSeconds']}') ?? 0;
  final pauseSecs = int.tryParse('${session['accumulatedPauseSeconds']}') ?? 0;
  final pauses = (session['pauseHistory'] as List?) ?? const [];

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: [
          const Icon(Remix.checkbox_circle_fill, color: AppColors.primary),
          const SizedBox(width: 8),
          Text('Work Session Completed',
              style:
                  AppTypography.inter(fontSize: 16, fontWeight: FontWeight.w800)),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _summaryRow('Start Time', formatTimeLocal(session['startTime'])),
            _summaryRow('End Time', formatTimeLocal(session['endTime'])),
            _summaryRow('Total Working Time', formatDurationReadable(workSecs)),
            _summaryRow('Total Paused Time', formatDurationReadable(pauseSecs)),
            if (pauses.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text('Pause / Resume History',
                  style: AppTypography.inter(
                      fontSize: 13, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              for (final p in pauses)
                if (p is Map)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '• ${formatTimeLocal(p['pausedAt'])} – ${formatTimeLocal(p['resumedAt'])} '
                      '(${formatDurationReadable(int.tryParse('${p['durationSeconds']}') ?? 0)})'
                      '${p['reason'] != null ? ' · ${p['reason']}' : ''}',
                      style: AppTypography.regular.copyWith(
                          fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
            ],
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}

Widget _summaryRow(String label, String value) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: AppTypography.regular
                .copyWith(fontSize: 13, color: AppColors.textSecondary)),
        Text(value,
            style: AppTypography.inter(
                fontSize: 13.5, fontWeight: FontWeight.w800)),
      ],
    ),
  );
}

class _WorkSessionHistorySheet extends ConsumerWidget {
  const _WorkSessionHistorySheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (context, controller) {
        return FutureBuilder<List<Map<String, dynamic>>>(
          future: ref.read(devRepositoryProvider).fetchWorkSessionHistory(),
          builder: (context, snapshot) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('Work Session History',
                      style: AppTypography.inter(
                          fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Expanded(
                        child: Center(
                            child: CircularProgressIndicator(
                                color: AppColors.primary)))
                  else if (snapshot.hasError)
                    Expanded(
                        child: Center(child: Text('${snapshot.error}')))
                  else if ((snapshot.data ?? const []).isEmpty)
                    Expanded(
                      child: Center(
                        child: Text('No work sessions recorded yet.',
                            style: AppTypography.regular.copyWith(
                                color: AppColors.textSecondary)),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView.separated(
                        controller: controller,
                        itemCount: snapshot.data!.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final item = snapshot.data![i];
                          final workSecs = int.tryParse(
                                  '${item['accumulatedWorkSeconds']}') ??
                              0;
                          final pauseSecs = int.tryParse(
                                  '${item['accumulatedPauseSeconds']}') ??
                              0;
                          final pauses =
                              (item['pauseHistory'] as List?) ?? const [];
                          final date = DateTime.tryParse(
                                  item['startTime']?.toString() ?? '')
                              ?.toLocal();
                          final dateStr = date == null
                              ? ''
                              : '${date.day}/${date.month}/${date.year}';
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                              border:
                                  Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      '$dateStr · ${formatTimeLocal(item['startTime'])} – ${formatTimeLocal(item['endTime'])}',
                                      style: AppTypography.inter(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800),
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.lightPrimary,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        item['status']?.toString() ?? '',
                                        style: AppTypography.inter(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.darkPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Worked: ${formatDurationReadable(workSecs)}  ·  Paused: ${formatDurationReadable(pauseSecs)}',
                                  style: AppTypography.regular.copyWith(
                                      fontSize: 12.5,
                                      color: AppColors.textPrimary),
                                ),
                                if (pauses.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  for (final p in pauses)
                                    if (p is Map)
                                      Text(
                                        'Pause: ${formatTimeLocal(p['pausedAt'])} – ${formatTimeLocal(p['resumedAt'])} (${formatDurationReadable(int.tryParse('${p['durationSeconds']}') ?? 0)})${p['reason'] != null ? ' · ${p['reason']}' : ''}',
                                        style: AppTypography.regular.copyWith(
                                            fontSize: 11.5,
                                            color: AppColors.textSecondary),
                                      ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
