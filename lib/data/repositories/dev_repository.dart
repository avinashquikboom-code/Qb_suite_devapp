import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_failure.dart';
import '../../core/network/dio_client.dart';

final devRepositoryProvider = Provider<DevRepository>((ref) {
  return DevRepository(ref.watch(dioProvider));
});

class DevRepository {
  DevRepository(this._dio);
  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on DioException catch (error) {
      throw error.error is AppFailure
          ? error.error as AppFailure
          : AppFailure.fromDio(error);
    }
  }

  dynamic _unwrap(dynamic body) {
    if (body is Map && body.containsKey('data')) return body['data'];
    return body;
  }

  List<Map<String, dynamic>> _listFrom(dynamic body) {
    final d = _unwrap(body);
    if (d is List) {
      return d.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    if (d is Map && d['items'] is List) {
      return (d['items'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
    if (d is Map && d['data'] is List) {
      return (d['data'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> fetchDashboardOverview() => _guard(() async {
    final dashFuture = _dio.get('/dev-app/dashboard');
    final tasksFuture = _dio.get('/dev-app/tasks');
    final activityFuture = _dio
        .get('/dev-app/activity', queryParameters: {'limit': 15})
        .catchError((_) => Response(requestOptions: RequestOptions()));
    final announcementsFuture = _dio
        .get('/admin/hrm/announcements')
        .catchError((_) => Response(requestOptions: RequestOptions()));

    final results = await Future.wait([
      dashFuture,
      tasksFuture,
      activityFuture,
      announcementsFuture,
    ]);
    final dash = _unwrap(results[0].data);
    final tasks = _listFrom(results[1].data);
    final activities = _listFrom(results[2].data);
    final announcements = _listFrom(results[3].data);
    return {
      'dashboard': dash is Map ? Map<String, dynamic>.from(dash) : <String, dynamic>{},
      'tasks': tasks,
      'activities': activities,
      'announcements': announcements,
    };
  });

  Future<List<Map<String, dynamic>>> fetchTasks({
    int? projectId,
    String? status,
    String? priority,
    String? search,
    String? scope,
    String? sortBy,
  }) => _guard(() async {
    try {
      final res = await _dio.get('/dev-app/tasks', queryParameters: {
        'projectId': ?projectId,
        if (status != null && status.isNotEmpty) 'status': status,
        if (priority != null && priority.isNotEmpty) 'priority': priority,
        if (search != null && search.isNotEmpty) 'search': search,
        if (scope != null && scope.isNotEmpty) 'scope': scope,
        if (sortBy != null && sortBy.isNotEmpty && sortBy != 'dueDate')
          'sortBy': sortBy,
      });
      return _listFrom(res.data);
    } on DioException catch (e) {
      // Fallback for servers that do not yet whitelist scope/priority/sortBy.
      if (e.response?.statusCode == 400) {
        final res = await _dio.get('/dev-app/tasks', queryParameters: {
          'projectId': ?projectId,
          if (status != null && status.isNotEmpty) 'status': status,
          if (search != null && search.isNotEmpty) 'search': search,
        });
        return _listFrom(res.data);
      }
      rethrow;
    }
  });

  Future<Map<String, dynamic>> fetchTaskDetail(int taskId) => _guard(() async {
    final res = await _dio.get('/dev-app/tasks/$taskId');
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<Map<String, dynamic>> createTask({
    required int projectId,
    required String title,
    String? description,
    String? category,
    String? priority,
    int? assignedEmployeeId,
    String? startDate,
    String? dueDate,
    double? estimatedHours,
    String? notes,
    List<Map<String, dynamic>>? attachments,
  }) => _guard(() async {
    final res = await _dio.post('/dev-app/tasks', data: {
      'projectId': projectId,
      'title': title.trim(),
      if (description != null && description.trim().isNotEmpty)
        'description': description.trim(),
      if (category != null && category.isNotEmpty) 'category': category,
      if (priority != null && priority.isNotEmpty) 'priority': priority,
      'assignedEmployeeId': ?assignedEmployeeId,
      if (startDate != null && startDate.isNotEmpty) 'startDate': startDate,
      if (dueDate != null && dueDate.isNotEmpty) 'dueDate': dueDate,
      'estimatedHours': ?estimatedHours,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      if (attachments != null && attachments.isNotEmpty) 'attachments': attachments,
      'source': 'DEV_APP',
    });
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<List<Map<String, dynamic>>> fetchTeamMembers() => _guard(() async {
    final res = await _dio.get('/dev-app/team-members');
    return _listFrom(res.data);
  });

  Future<void> updateTask(int taskId, {String? status, int? progressPercent, String? notes}) =>
      _guard(() async {
        await _dio.patch('/dev-app/tasks/$taskId', data: {
          'status': ?status,
          'progressPercent': ?progressPercent,
          'notes': ?notes,
        });
      });

  Future<void> addTaskComment(int taskId, String comment) => _guard(() async {
    await _dio.post('/dev-app/tasks/$taskId/comments', data: {'comment': comment});
  });

  Future<Map<String, dynamic>> assignTask(
    int taskId, {
    required int assignedEmployeeId,
    String? reason,
    String? notes,
  }) => _guard(() async {
    final res = await _dio.post('/development/tasks/$taskId/assign', data: {
      'assignedEmployeeId': assignedEmployeeId,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    });
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<Map<String, dynamic>> transferTask(
    int taskId, {
    required int newAssigneeId,
    required String reason,
    String? notes,
  }) => _guard(() async {
    final res = await _dio.post('/development/tasks/$taskId/transfer', data: {
      'newAssigneeId': newAssigneeId,
      'reason': reason.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    });
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<List<Map<String, dynamic>>> fetchTaskAssignmentHistory(int taskId) =>
      _guard(() async {
        final res =
            await _dio.get('/development/tasks/$taskId/assignment-history');
        return _listFrom(res.data);
      });

  Future<List<Map<String, dynamic>>> fetchProjects({String? search}) async {
    final res = await _dio.get('/dev-app/projects', queryParameters: {
      if (search != null && search.isNotEmpty) 'search': search,
    });
    return _listFrom(res.data);
  }

  Future<Map<String, dynamic>> fetchProjectDetail(int projectId) async {
    final res = await _dio.get('/dev-app/projects/$projectId');
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  Future<Map<String, dynamic>> createDevProject(Map<String, dynamic> body) =>
      _guard(() async {
        final res = await _dio.post('/dev-app/projects', data: body);
        final d = _unwrap(res.data);
        return d is Map ? Map<String, dynamic>.from(d) : {};
      });

  Future<Map<String, dynamic>> resubmitDevProject(
    int projectId,
    Map<String, dynamic> body,
  ) =>
      _guard(() async {
        final res = await _dio.post('/dev-app/projects/$projectId/submit', data: body);
        final d = _unwrap(res.data);
        return d is Map ? Map<String, dynamic>.from(d) : {};
      });

  Future<Map<String, dynamic>> addProjectTeamMember(
    int projectId,
    Map<String, dynamic> body,
  ) =>
      _guard(() async {
        final res = await _dio.post('/dev-app/projects/$projectId/team', data: body);
        final d = _unwrap(res.data);
        return d is Map ? Map<String, dynamic>.from(d) : {};
      });

  Future<Map<String, dynamic>> updateProjectTeamMember(
    int projectId,
    int assignmentId,
    Map<String, dynamic> body,
  ) =>
      _guard(() async {
        final res = await _dio.patch(
          '/dev-app/projects/$projectId/team/$assignmentId',
          data: body,
        );
        final d = _unwrap(res.data);
        return d is Map ? Map<String, dynamic>.from(d) : {};
      });

  Future<void> removeProjectTeamMember(int projectId, int assignmentId) =>
      _guard(() async {
        await _dio.delete('/dev-app/projects/$projectId/team/$assignmentId');
      });

  Future<List<Map<String, dynamic>>> fetchProjectTasks(int projectId) =>
      _guard(() async {
        final res = await _dio.get('/dev-app/projects/$projectId/tasks');
        return _listFrom(res.data);
      });

  Future<List<Map<String, dynamic>>> fetchProjectIssues(int projectId) =>
      _guard(() async {
        final res = await _dio.get('/dev-app/projects/$projectId/issues');
        return _listFrom(res.data);
      });

  Future<Map<String, dynamic>> fetchIssueStats() => _guard(() async {
    try {
      final res = await _dio.get('/development/issues/stats');
      final d = _unwrap(res.data);
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        final res = await _dio.get('/dev-app/issues');
        final rows = _listFrom(res.data);
        return {
          'totalIssues': rows.length,
          'openIssues': rows.where((r) => r['status'] == 'OPEN').length,
          'inProgressIssues':
              rows.where((r) => r['status'] == 'IN_PROGRESS').length,
          'criticalIssues':
              rows.where((r) => r['severity'] == 'CRITICAL').length,
          'fixedIssues': rows.where((r) => r['status'] == 'FIXED').length,
          'reopenedIssues': rows.where((r) => r['status'] == 'REOPENED').length,
        };
      }
      rethrow;
    }
  });

  Future<List<Map<String, dynamic>>> fetchIssues({
    int? projectId,
    String? status,
    String? severity,
    String? priority,
    String? issueType,
    String? scope,
    String? search,
    int? page,
    int limit = 25,
  }) => _guard(() async {
    try {
      final res = await _dio.get('/development/issues', queryParameters: {
        'projectId': ?projectId,
        if (status != null && status.isNotEmpty) 'status': status,
        if (severity != null && severity.isNotEmpty) 'severity': severity,
        if (priority != null && priority.isNotEmpty) 'priority': priority,
        if (issueType != null && issueType.isNotEmpty) 'issueType': issueType,
        if (scope != null && scope.isNotEmpty) 'scope': scope,
        if (search != null && search.isNotEmpty) 'search': search,
        'page': ?page,
        if (page != null) 'limit': limit,
      });
      return _listFrom(res.data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        final res = await _dio.get('/dev-app/issues', queryParameters: {
          'projectId': ?projectId,
          if (status != null && status.isNotEmpty) 'status': status,
          if (severity != null && severity.isNotEmpty) 'severity': severity,
          if (search != null && search.isNotEmpty) 'search': search,
        });
        return _listFrom(res.data);
      }
      rethrow;
    }
  });

  Future<Map<String, dynamic>> fetchIssueDetail(int issueId) => _guard(() async {
    try {
      final res = await _dio.get('/development/issues/$issueId');
      final d = _unwrap(res.data);
      return d is Map ? Map<String, dynamic>.from(d) : {};
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        final res = await _dio.get('/dev-app/issues/$issueId');
        final d = _unwrap(res.data);
        return d is Map ? Map<String, dynamic>.from(d) : {};
      }
      rethrow;
    }
  });

  Future<Map<String, dynamic>> uploadDevAttachment(
    String filePath, {
    String? fileName,
    void Function(int sent, int total)? onSendProgress,
  }) => _guard(() async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath, filename: fileName),
    });
    final res = await _dio.post(
      '/dev-app/attachments',
      data: formData,
      onSendProgress: onSendProgress,
    );
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<void> addTaskAttachments(
    int taskId,
    List<Map<String, dynamic>> attachments,
  ) => _guard(() async {
    await _dio.post(
      '/dev-app/tasks/$taskId/attachments',
      data: {'attachments': attachments},
    );
  });

  Future<void> createIssue({
    required int projectId,
    required String title,
    String? description,
    String? reproductionSteps,
    required String severity,
    required String priority,
    String? issueType,
    int? relatedTaskId,
    String? expectedResult,
    String? actualResult,
    String? notes,
    List<Map<String, dynamic>>? attachmentsJson,
  }) => _guard(() async {
    await _dio.post('/dev-app/issues', data: {
      'projectId': projectId,
      'title': title,
      if (description != null && description.isNotEmpty) 'description': description,
      if (reproductionSteps != null && reproductionSteps.isNotEmpty)
        'reproductionSteps': reproductionSteps,
      'severity': severity,
      'priority': priority,
      if (issueType != null && issueType.isNotEmpty) 'issueType': issueType,
      'relatedTaskId': ?relatedTaskId,
      if (expectedResult != null && expectedResult.isNotEmpty)
        'expectedResult': expectedResult,
      if (actualResult != null && actualResult.isNotEmpty)
        'actualResult': actualResult,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
      'attachmentsJson': ?attachmentsJson,
    });
  });

  Future<Map<String, dynamic>> uploadAttachmentFile({
    required String filePath,
    required String fileName,
  }) => _guard(() async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath, filename: fileName),
    });
    final res = await _dio.post('/development/attachments', data: form);
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<void> addIssueAttachments(int issueId, List<Map<String, dynamic>> attachments) =>
      _guard(() async {
        await _dio.post('/development/issues/$issueId/attachments',
            data: {'attachments': attachments});
      });

  Future<String> getSignedAttachmentUrl(String key) => _guard(() async {
    final res = await _dio.get('/development/attachments/signed-url',
        queryParameters: {'key': key});
    final d = _unwrap(res.data);
    if (d is Map && d['url'] != null) return d['url'].toString();
    return '';
  });

  Future<Map<String, dynamic>> assignIssue(
    int issueId, {
    required int assignedToId,
    String? notes,
    String? dueDate,
  }) => _guard(() async {
    final res = await _dio.post('/development/issues/$issueId/assign', data: {
      'assignedToId': assignedToId,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      if (dueDate != null && dueDate.isNotEmpty) 'dueDate': dueDate,
    });
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<void> reviewFeatureRequest(
    int issueId, {
    required String decision,
    String? reason,
  }) => _guard(() async {
    await _dio.post('/development/issues/$issueId/feature-review', data: {
      'decision': decision,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
  });

  Future<Map<String, dynamic>> convertIssueToTask(
    int issueId, {
    int? assignedEmployeeId,
    String? priority,
    String? dueDate,
    String? notes,
  }) => _guard(() async {
    final res = await _dio.post('/dev-app/issues/$issueId/convert-to-task', data: {
      'assignedEmployeeId': ?assignedEmployeeId,
      if (priority != null && priority.isNotEmpty) 'priority': priority,
      if (dueDate != null && dueDate.isNotEmpty) 'dueDate': dueDate,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    });
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<void> updateIssueStatus(int issueId, String status, {String? notes}) =>
      _guard(() async {
        await _dio.patch('/development/issues/$issueId/status', data: {
          'status': status,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        });
      });

  Future<void> addIssueComment(int issueId, String comment) async {
    await _dio.post('/dev-app/issues/$issueId/comments', data: {'comment': comment});
  }

  Future<List<Map<String, dynamic>>> fetchActivity() async {
    final res = await _dio.get('/dev-app/activity', queryParameters: {'limit': 50});
    return _listFrom(res.data);
  }

  // ─── Work Sessions ───

  Future<Map<String, dynamic>> fetchCurrentWorkSession() => _guard(() async {
    final res = await _dio.get('/development/work-sessions/current');
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<Map<String, dynamic>> startWorkSession({
    int? projectId,
    int? taskId,
    String? notes,
  }) => _guard(() async {
    final res = await _dio.post('/development/work-sessions/start', data: {
      'projectId': ?projectId,
      'taskId': ?taskId,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    });
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<Map<String, dynamic>> pauseWorkSession({String? reason}) => _guard(() async {
    final res = await _dio.post('/development/work-sessions/pause', data: {
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<Map<String, dynamic>> resumeWorkSession({String? note}) => _guard(() async {
    final res = await _dio.post('/development/work-sessions/resume', data: {
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<Map<String, dynamic>> completeWorkSession({String? notes}) => _guard(() async {
    final res = await _dio.post('/development/work-sessions/complete', data: {
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    });
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<List<Map<String, dynamic>>> fetchWorkSessionHistory({
    int page = 1,
    int limit = 20,
  }) => _guard(() async {
    final res = await _dio.get('/development/work-sessions/history', queryParameters: {
      'page': page,
      'limit': limit,
    });
    return _listFrom(res.data);
  });

  // ─── Development Overtime ───

  Future<List<Map<String, dynamic>>> fetchDevOvertime({String? status}) => _guard(() async {
    final res = await _dio.get('/development/overtime', queryParameters: {
      'limit': 50,
      if (status != null && status.isNotEmpty) 'status': status,
    });
    return _listFrom(res.data);
  });

  Future<Map<String, dynamic>> fetchDevOvertimeDetail(int id) => _guard(() async {
    final res = await _dio.get('/development/overtime/$id');
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<Map<String, dynamic>> applyDevOvertime(Map<String, dynamic> body) => _guard(() async {
    final res = await _dio.post('/development/overtime', data: body);
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  });

  Future<void> cancelDevOvertime(
    int id, {
    required String reason,
    String? remarks,
  }) => _guard(() async {
    await _dio.post('/development/overtime/$id/cancel', data: {
      'reason': reason,
      if (remarks != null && remarks.trim().isNotEmpty) 'remarks': remarks.trim(),
    });
  });
}
