import 'package:qb_production/data/repositories/dev_repository.dart';
import 'package:qb_production/features/dev_workspace/presentation/views/dev_overtime_view.dart';
import 'package:qb_production/features/dev_workspace/presentation/views/dev_work_session_card.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _MockDevRepo extends DevRepository {
  _MockDevRepo({
    this.sessionPayload,
    this.overtimeRows = const [],
    this.failSession = false,
  }) : super(Dio());

  final Map<String, dynamic>? sessionPayload;
  final List<Map<String, dynamic>> overtimeRows;
  bool failSession;

  @override
  Future<Map<String, dynamic>> fetchCurrentWorkSession() async {
    if (failSession) throw Exception('Server unavailable');
    return sessionPayload ??
        {'session': null, 'serverTime': DateTime.now().toIso8601String()};
  }

  @override
  Future<List<Map<String, dynamic>>> fetchDevOvertime({String? status}) async =>
      overtimeRows;
}

void main() {
  test('duration formatters format HMS and readable durations accurately', () {
    expect(formatDurationHms(22500), '06:15:00');
    expect(formatDurationHms(2700), '00:45:00');
    expect(formatDurationReadable(22500), '6h 15m');
    expect(formatDurationReadable(2700), '45m');
  });

  testWidgets('DevWorkSessionCard shows Start Work Session when no session is active',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devRepositoryProvider.overrideWithValue(_MockDevRepo()),
        ],
        child: const MaterialApp(home: Scaffold(body: DevWorkSessionCard())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Start Work Session'), findsOneWidget);
  });

  testWidgets('DevWorkSessionCard shows PAUSED status and Resume Work when paused',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devRepositoryProvider.overrideWithValue(
            _MockDevRepo(sessionPayload: {
              'session': {
                'id': 1,
                'status': 'PAUSED',
                'startTime': '2026-12-10T04:30:00.000Z',
                'currentPauseStartedAt': '2026-12-10T06:30:00.000Z',
                'liveWorkSeconds': 7200,
                'livePauseSeconds': 900,
                'currentPauseSeconds': 900,
              },
            }),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: DevWorkSessionCard())),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('PAUSED'), findsOneWidget);
    expect(find.text('Resume Work'), findsOneWidget);
    expect(find.text('02:00:00'), findsOneWidget);
  });

  testWidgets('DevOvertimeView displays OT requests and Cancel OT button for PENDING',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devRepositoryProvider.overrideWithValue(
            _MockDevRepo(overtimeRows: [
              {
                'id': 11,
                'overtimeDate': '2026-12-10T00:00:00.000Z',
                'startTime': '19:00',
                'endTime': '21:00',
                'totalMinutes': 120,
                'overtimeType': 'AFTER_SHIFT',
                'reason': 'Release deployment',
                'status': 'PENDING',
              },
            ]),
          ),
        ],
        child: const MaterialApp(home: DevOvertimeView()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Release deployment'), findsOneWidget);
    expect(find.text('Cancel OT'), findsOneWidget);
  });

  testWidgets('DevWorkSessionCard shows Retry on API error and recovers on retry',
      (tester) async {
    final repo = _MockDevRepo(failSession: true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: Scaffold(body: DevWorkSessionCard())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);

    repo.failSession = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Start Work Session'), findsOneWidget);
  });
}
