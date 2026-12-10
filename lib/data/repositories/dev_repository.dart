import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';

final devRepositoryProvider = Provider<DevRepository>((ref) {
  return DevRepository(ref.watch(dioProvider));
});

class DevRepository {
  DevRepository(this._dio);
  final Dio _dio;

  dynamic _unwrap(dynamic body) {
    if (body is Map && body.containsKey('data')) return body['data'];
    return body;
  }

  List<Map<String, dynamic>> _listFrom(dynamic body) {
    final d = _unwrap(body);
    if (d is List) {
      return d.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    if (d is Map && d['data'] is List) {
      return (d['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> fetchDashboardOverview() async {
    final results = await Future.wait([
      _dio.get('/dev-app/dashboard').catchError((_) => Response(requestOptions: RequestOptions())),
      _dio.get('/dev-app/tasks').catchError((_) => Response(requestOptions: RequestOptions())),
      _dio.get('/dev-app/activity', queryParameters: {'limit': 15}).catchError((_) => Response(requestOptions: RequestOptions())),
      _dio.get('/hrm/announcements').catchError((_) => Response(requestOptions: RequestOptions())),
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
  }

  Future<List<Map<String, dynamic>>> fetchTasks({
    int? projectId,
    String? status,
    String? priority,
    String? search,
  }) async {
    final res = await _dio.get('/dev-app/tasks', queryParameters: {
      'projectId': ?projectId,
      if (status != null && status.isNotEmpty) 'status': status,
      if (priority != null && priority.isNotEmpty) 'priority': priority,
      if (search != null && search.isNotEmpty) 'search': search,
    });
    return _listFrom(res.data);
  }

  Future<Map<String, dynamic>> fetchTaskDetail(int taskId) async {
    final res = await _dio.get('/dev-app/tasks/$taskId');
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  Future<void> updateTask(int taskId, {String? status, int? progressPercent, String? notes}) async {
    await _dio.patch('/dev-app/tasks/$taskId', data: {
      'status': ?status,
      'progressPercent': ?progressPercent,
      'notes': ?notes,
    });
  }

  Future<void> addTaskComment(int taskId, String comment) async {
    await _dio.post('/dev-app/tasks/$taskId/comments', data: {'comment': comment});
  }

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

  Future<List<Map<String, dynamic>>> fetchIssues({
    int? projectId,
    String? status,
    String? severity,
    String? search,
  }) async {
    final res = await _dio.get('/dev-app/issues', queryParameters: {
      'projectId': ?projectId,
      if (status != null && status.isNotEmpty) 'status': status,
      if (severity != null && severity.isNotEmpty) 'severity': severity,
      if (search != null && search.isNotEmpty) 'search': search,
    });
    return _listFrom(res.data);
  }

  Future<Map<String, dynamic>> fetchIssueDetail(int issueId) async {
    final res = await _dio.get('/dev-app/issues/$issueId');
    final d = _unwrap(res.data);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  Future<void> createIssue({
    required int projectId,
    required String title,
    String? description,
    String? reproductionSteps,
    required String severity,
    required String priority,
  }) async {
    await _dio.post('/dev-app/issues', data: {
      'projectId': projectId,
      'title': title,
      if (description != null && description.isNotEmpty) 'description': description,
      if (reproductionSteps != null && reproductionSteps.isNotEmpty) 'reproductionSteps': reproductionSteps,
      'severity': severity,
      'priority': priority,
    });
  }

  Future<void> updateIssueStatus(int issueId, String status) async {
    await _dio.patch('/dev-app/issues/$issueId', data: {'status': status});
  }

  Future<void> addIssueComment(int issueId, String comment) async {
    await _dio.post('/dev-app/issues/$issueId/comments', data: {'comment': comment});
  }

  Future<List<Map<String, dynamic>>> fetchActivity() async {
    final res = await _dio.get('/dev-app/activity', queryParameters: {'limit': 50});
    return _listFrom(res.data);
  }
}
